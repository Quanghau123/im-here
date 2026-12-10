import AVFoundation
import SwiftUI
import UIKit

/// AVFoundation owns the preview connection on the session executor. UIKit only hosts and sizes the layer.
final class SelfieCameraPreviewSource: @unchecked Sendable {
    fileprivate let session: AVCaptureSession
    fileprivate let layer: AVCaptureVideoPreviewLayer

    @MainActor
    init() {
        session = AVCaptureSession()
        layer = AVCaptureVideoPreviewLayer()
        layer.videoGravity = .resizeAspectFill
    }

    var notificationSource: AnyObject { session }
}

struct SelfieCameraPreview: UIViewRepresentable {
    let source: SelfieCameraPreviewSource
    let onFocus: (CGPoint, CGPoint) -> Void

    func makeUIView(context: Context) -> PreviewView {
        PreviewView(layer: source.layer)
    }

    func updateUIView(_ view: PreviewView, context: Context) {
        view.onFocus = onFocus
    }

    final class PreviewView: UIView {
        private let previewLayer: AVCaptureVideoPreviewLayer
        var onFocus: ((CGPoint, CGPoint) -> Void)?

        init(layer: AVCaptureVideoPreviewLayer) {
            previewLayer = layer
            super.init(frame: .zero)
            self.layer.addSublayer(layer)
            addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(focus(_:))))
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            previewLayer.frame = bounds
            CATransaction.commit()
        }

        @objc private func focus(_ gesture: UITapGestureRecognizer) {
            let point = gesture.location(in: self)
            let devicePoint = previewLayer.captureDevicePointConverted(fromLayerPoint: point)
            onFocus?(point, devicePoint)
        }
    }
}

actor SelfieCameraSession {
    enum Failure: LocalizedError {
        case missingCamera
        case configuration(String)
        case notRunning
        case capture(String)

        var errorDescription: String? {
            switch self {
            case .missingCamera: "Failure.missingCamera"
            case .configuration(let step): "Failure.configuration at \(step)"
            case .notRunning: "Failure.notRunning: isRunning=false isInterrupted=false after startRunning"
            case .capture(let reason): "Failure.capture: \(reason)"
            }
        }
    }

    // startRunning/stopRunning block, so camera work has a dedicated serial executor.
    private let queue = DispatchSerialQueue(label: "imin.selfie-camera")
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    nonisolated let preview: SelfieCameraPreviewSource
    private var session: AVCaptureSession { preview.session }
    private let photos = AVCapturePhotoOutput()
    private let movies = AVCaptureMovieFileOutput()
    private var device: AVCaptureDevice?
    private var rotation: AVCaptureDevice.RotationCoordinator?
    private var rotationObservation: NSKeyValueObservation?
    private var desiredRotation: CGFloat = 90
    private var photoDelegate: PhotoDelegate?
    private var movieDelegate: MovieDelegate?

    init(preview: SelfieCameraPreviewSource) {
        self.preview = preview
    }

    static func hasFrontCamera() -> Bool { frontCamera() != nil }

    private static func frontCamera() -> AVCaptureDevice? {
        AVCaptureDevice.default(.builtInTrueDepthCamera, for: .video, position: .front)
            ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
    }

    func start() throws -> Bool {
        try Task.checkCancellation()
        if device == nil { try configure() }
        try Task.checkCancellation()
        if !session.isRunning { session.startRunning() }
        let isRunning = session.isRunning
        guard isRunning || session.isInterrupted else { throw Failure.notRunning }
        return isRunning
    }

    func stop() {
        stopMovie()
        if session.isRunning { session.stopRunning() }
    }

    private func configure() throws {
        guard let camera = Self.frontCamera() else { throw Failure.missingCamera }
        let input: AVCaptureDeviceInput
        do {
            input = try AVCaptureDeviceInput(device: camera)
        } catch {
            CameraDiagnostics.log("configure AVCaptureDeviceInput (\(camera.deviceType.rawValue))", error: error)
            throw error
        }
        try configureGraph(input: input)

        preview.layer.session = session
        guard let previewConnection = preview.layer.connection else {
            preview.layer.session = nil
            session.beginConfiguration()
            clearGraph()
            session.commitConfiguration()
            throw Failure.configuration("preview connection missing")
        }
        for connection in [previewConnection, photos.connection(with: .video), movies.connection(with: .video)].compactMap({ $0 }) {
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
            if connection.isVideoStabilizationSupported {
                connection.preferredVideoStabilizationMode = .off
            }
        }

        movies.maxRecordedDuration = CMTime(seconds: VideoProcessor.maxDurationSeconds, preferredTimescale: 600)
        if let connection = movies.connection(with: .video),
           movies.supportedOutputSettingsKeys(for: connection).contains(AVVideoCodecKey),
           movies.availableVideoCodecTypes.contains(.h264) {
            movies.setOutputSettings([AVVideoCodecKey: AVVideoCodecType.h264], for: connection)
        }

        device = camera
        let coordinator = AVCaptureDevice.RotationCoordinator(device: camera, previewLayer: preview.layer)
        rotation = coordinator
        rotationObservation = coordinator.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.new]) {
            [weak self] _, change in
            guard let angle = change.newValue else { return }
            Task { await self?.updateRotation(angle: angle) }
        }
        updateRotation(angle: coordinator.videoRotationAngleForHorizonLevelPreview)
    }

    private func configureGraph(input: AVCaptureDeviceInput) throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        if session.canSetSessionPreset(.high) { session.sessionPreset = .high }
        guard session.canAddInput(input) else { throw Failure.configuration("canAddInput") }
        session.addInput(input)

        do {
            guard session.canAddOutput(photos) else { throw Failure.configuration("canAddOutput(photos)") }
            session.addOutput(photos)
            guard session.canAddOutput(movies) else { throw Failure.configuration("canAddOutput(movies)") }
            session.addOutput(movies)
        } catch {
            clearGraph()
            throw error
        }
    }

    private func clearGraph() {
        for output in session.outputs { session.removeOutput(output) }
        for input in session.inputs { session.removeInput(input) }
    }

    private func updateRotation(angle: CGFloat) {
        desiredRotation = angle
        guard photoDelegate == nil, movieDelegate == nil else { return }
        // The saved image uses the same right-angle orientation as the visible viewfinder.
        let angle = ((angle / 90).rounded() * 90).truncatingRemainder(dividingBy: 360)
        for connection in [preview.layer.connection, photos.connection(with: .video), movies.connection(with: .video)].compactMap({ $0 }) {
            if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
        }
    }

    func focus(at point: CGPoint) {
        guard let device, session.isRunning, (0...1).contains(point.x), (0...1).contains(point.y) else { return }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            if device.isFocusPointOfInterestSupported, device.isFocusModeSupported(.autoFocus) {
                device.focusPointOfInterest = point
                device.focusMode = .autoFocus
            }
            if device.isExposurePointOfInterestSupported, device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposurePointOfInterest = point
                device.exposureMode = .continuousAutoExposure
            }
        } catch {
            // Capture still works with the current focus and exposure.
        }
    }

    func takePhoto() async throws -> UIImage {
        try Task.checkCancellation()
        _ = try captureConnection(for: photos, inFlight: photoDelegate != nil, event: "takePhoto preflight")
        defer {
            photoDelegate = nil
            updateRotation(angle: desiredRotation)
        }
        let data = try await withCheckedThrowingContinuation { continuation in
            let delegate = PhotoDelegate(continuation)
            photoDelegate = delegate
            photos.capturePhoto(with: AVCapturePhotoSettings(), delegate: delegate)
        }
        guard let image = UIImage(data: data) else {
            let failure = Failure.capture("UIImage could not decode photo data")
            CameraDiagnostics.log("takePhoto", error: failure)
            throw failure
        }
        return SelfieFraming.cropPhoto(image)
    }

    func record(to url: URL, started: @escaping @Sendable () -> Void) async throws {
        try Task.checkCancellation()
        let connection = try captureConnection(for: movies, inFlight: movieDelegate != nil, event: "record preflight")
        let cameraType = device?.deviceType.rawValue ?? "unknown"
        let codec = movies.outputSettings(for: connection)[AVVideoCodecKey] as? String ?? "default"
        CameraDiagnostics.log(
            "record startRecording device=\(cameraType) preset=\(session.sessionPreset.rawValue) "
                + "codec=\(codec) rotation=\(connection.videoRotationAngle) maxSeconds=\(movies.maxRecordedDuration.seconds)",
            level: .info
        )
        defer {
            movieDelegate = nil
            updateRotation(angle: desiredRotation)
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            let delegate = MovieDelegate(continuation, started: started)
            movieDelegate = delegate
            movies.startRecording(to: url, recordingDelegate: delegate)
        }
    }

    private func captureConnection(for output: AVCaptureOutput, inFlight: Bool, event: String) throws -> AVCaptureConnection {
        let connection = output.connection(with: .video)
        let isRunning = session.isRunning
        let isInterrupted = session.isInterrupted
        let isEnabled = connection?.isEnabled == true
        let isActive = connection?.isActive == true
        guard let connection, isRunning, !isInterrupted, !inFlight, isEnabled, isActive else {
            let failure = Failure.capture(
                "isRunning=\(isRunning) isInterrupted=\(isInterrupted) inFlight=\(inFlight) "
                    + "videoConnection=\(connection != nil) isEnabled=\(isEnabled) isActive=\(isActive)"
            )
            CameraDiagnostics.log(event, error: failure)
            throw failure
        }
        return connection
    }

    func stopMovie() {
        if movies.isRecording { movies.stopRecording() }
    }
}

private final class PhotoDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: CheckedContinuation<Data, any Error>
    // AVFoundation calls all photo delegate methods on one queue.
    private var processed: Result<Data, any Error>?

    init(_ completion: CheckedContinuation<Data, any Error>) {
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        if let error {
            CameraDiagnostics.log("PhotoDelegate didFinishProcessingPhoto", error: error)
            processed = .failure(error)
        } else if let data = photo.fileDataRepresentation() {
            processed = .success(data)
        }
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
        error: (any Error)?
    ) {
        if let error {
            CameraDiagnostics.log("PhotoDelegate didFinishCapture", error: error)
            completion.resume(throwing: error)
        } else if let processed {
            completion.resume(with: processed)
        } else {
            let failure = SelfieCameraSession.Failure.capture("photo data missing")
            CameraDiagnostics.log("PhotoDelegate didFinishCapture", error: failure)
            completion.resume(throwing: failure)
        }
    }
}

private final class MovieDelegate: NSObject, AVCaptureFileOutputRecordingDelegate {
    let completion: CheckedContinuation<Void, any Error>
    let started: @Sendable () -> Void

    init(_ completion: CheckedContinuation<Void, any Error>, started: @escaping @Sendable () -> Void) {
        self.completion = completion
        self.started = started
    }

    func fileOutput(_ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        started()
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo fileURL: URL, from connections: [AVCaptureConnection], error: (any Error)?) {
        guard let error else {
            completion.resume()
            return
        }
        let finished = (error as NSError).userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool == true
        CameraDiagnostics.log("MovieDelegate didFinishRecording successfullyFinished=\(finished)", error: error,
                              level: finished ? .info : .error)
        completion.resume(with: finished ? .success(()) : .failure(error))
    }
}
