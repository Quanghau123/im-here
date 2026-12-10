import AVFoundation
import Combine
import SwiftUI
import UIKit

struct SelfieCaptureView: View {
    let context: SelfieCaptureContext
    let onConfirm: (ConfirmedSelfie) -> Void
    let onCancel: () -> Void

    @Environment(AttendanceStore.self) private var store
    @Environment(\.sky) private var sky
    @Environment(\.clock) private var clock
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @AccessibilityFocusState private var reviewFocused: Bool

    @State private var camera = SelfieCameraSession(preview: SelfieCameraPreviewSource())
    @State private var flow = SelfieCaptureState()
    @State private var review: SelfieReview?
    @State private var sessionReady = false
    @State private var interrupted = false
    @State private var sessionRevision = 0
    @State private var closing = false
    @State private var operation: Task<Void, Never>?
    @State private var exporting = false
    @State private var error: String?
    @State private var flash: Double = 0
    @State private var focusPoint: CGPoint?
    @State private var shotCount = 0
    @State private var recordCount = 0
    @State private var finishedCount = 0
    @State private var acceptedCount = 0
    @State private var retakeCount = 0

    @State private var timeOrigin = ContinuousClock.now

    private var now: Duration { ContinuousClock.now - timeOrigin }
    private var videoLimit: Duration { .seconds(VideoProcessor.maxDurationSeconds) }
    private var secondsLimit: Int { Int(VideoProcessor.maxDurationSeconds) }
    private var wantsSession: Bool {
        !closing && !flow.isReview && scenePhase != .background && flow.phase != .unavailable(.sessionFailed)
    }
    private var canCapture: Bool { sessionReady && !interrupted && !closing && scenePhase == .active }
    private var isRecording: Bool { flow.recording != nil }
    private var isBusy: Bool { operation != nil || isRecording }
    #if targetEnvironment(simulator)
    @State private var simulatorImage: UIImage?
    #endif

    var body: some View {
        VStack(spacing: 10) {
            topBar.layoutPriority(1)
            GeometryReader { geometry in
                let width = min(geometry.size.width, geometry.size.height * SelfieFraming.aspectRatio)
                frame
                    .frame(width: width, height: width / SelfieFraming.aspectRatio)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 16)
            controls
                .padding(.horizontal, 20)
                .frame(minHeight: 122, alignment: .bottom)
                .layoutPriority(1)
        }
        .padding(.top, 8)
        .padding(.bottom, 16)
        .background { SkyBackground(paused: true) }
        .preferredColorScheme(sky.isDark ? .dark : .light)
        .interactiveDismissDisabled()
        .accessibilityAction(.escape) { if !exporting && !isRecording { close() } }
        .task(id: SessionDemand(runs: wantsSession, revision: sessionRevision)) { await updateSession() }
        .task(id: flow.recording?.startedAt) { await finishSimulatedRecordingAtLimit() }
        .task(id: focusPoint) {
            guard focusPoint != nil else { return }
            do {
                try await Task.sleep(for: .milliseconds(800))
                withAnimation(.easeOut(duration: 0.15)) { focusPoint = nil }
            } catch {}
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background, !flow.isReview {
                abandonCapture()
                interrupted = false
            }
            if phase == .active, flow.phase == .denied {
                sessionRevision += 1
            }
        }
        .onReceive(sessionNotifications(AVCaptureSession.wasInterruptedNotification)) { _ in
            guard wantsSession else { return }
            interrupted = true
            abandonCapture()
        }
        .onReceive(sessionNotifications(AVCaptureSession.interruptionEndedNotification)) { _ in
            interrupted = false
            if wantsSession { sessionRevision += 1 }
        }
        .onReceive(sessionNotifications(AVCaptureSession.runtimeErrorNotification)) { notification in
            handleRuntimeError(notification)
        }
        .onDisappear(perform: shutDown)
        .sensoryFeedback(.impact(weight: .medium), trigger: shotCount)
        .sensoryFeedback(.impact(weight: .light), trigger: recordCount)
        .sensoryFeedback(.impact(weight: .medium), trigger: finishedCount)
        .sensoryFeedback(.impact(weight: .medium), trigger: acceptedCount)
        .sensoryFeedback(.selection, trigger: retakeCount)
    }

    private struct SessionDemand: Equatable {
        let runs: Bool
        let revision: Int
    }

    private func sessionNotifications(_ name: Notification.Name) -> some Publisher<Notification, Never> {
        NotificationCenter.default.publisher(for: name, object: camera.preview.notificationSource)
            .receive(on: RunLoop.main)
    }

    private var cardShape: RoundedRectangle { RoundedRectangle(cornerRadius: Metrics.cardCorner) }

    private func stamp(at date: Date = .now) -> SelfieCaptureContext.Stamp {
        review?.stamp ?? context.stamp(now: clock.adjust(date, calendar: store.calendar), calendar: store.calendar)
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(sky.ink)
                    .frame(width: 44, height: 44)
                    .glassPill(interactive: true)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Đóng camera")
            .accessibilityHint("Huỷ và quay về màn hình trước")
            .accessibilityInputLabels(["Đóng", "Huỷ"])
            .accessibilityIdentifier("selfie.close")
            .disabled(exporting || isRecording)
            .opacity(isRecording ? 0.35 : 1)

            Group {
                if let recording = flow.recording {
                    TimelineView(.animation(minimumInterval: 1.0 / 12, paused: recording.stoppedAt != nil)) { _ in
                        let elapsed = Int(recording.elapsed(at: now, limit: videoLimit) / .seconds(1))
                        let pulse = reduceMotion ? 1 : 0.675 + 0.325 * cos((now / .seconds(1)) * .pi * 2)
                        pill("0:0\(elapsed) / 0:0\(secondsLimit)", dotOpacity: pulse)
                            .accessibilityLabel("Đang quay, \(elapsed) trên \(secondsLimit) giây")
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                } else {
                    TimelineView(.everyMinute) { timeline in
                        let stamp = stamp(at: timeline.date)
                        pill(stamp.pillLabel)
                            .accessibilityLabel(stamp.spokenPill)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
        }
        .padding(.horizontal, 20)
    }

    private func pill(_ title: String, dotOpacity: Double = 1) -> some View {
        HStack(spacing: 7) {
            Circle().fill(sky.accent).frame(width: 7, height: 7).opacity(dotOpacity)
            Text(title)
                .font(.system(.subheadline, design: .rounded, weight: .semibold).monospacedDigit())
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(sky.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(minHeight: 36)
        .glassPill()
        .accessibilityElement(children: .ignore)
    }

    private var frame: some View {
        ZStack {
            switch flow.phase {
            case .review:
                if let review {
                    SelfieReviewPanel(review: review, focused: $reviewFocused)
                        .transition(.opacity)
                }
            case .denied:
                SelfieCameraMessage.denied.panel
            case let .unavailable(reason):
                message(for: reason).panel
            case .idle, .recording:
                viewfinder
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(cardShape)
        .shadow(color: Sky.shadow.opacity(0.25), radius: 24, y: 14)
    }

    private var viewfinder: some View {
        ZStack {
            if sky.isDark {
                sky.viewfinderGlass
            } else {
                RadialGradient(colors: [sky.viewfinderTop, sky.viewfinderBottom],
                               center: .center, startRadius: 0, endRadius: 300)
            }

            #if targetEnvironment(simulator)
            if let simulatorImage {
                Color.clear
                    .overlay { Image(uiImage: simulatorImage).resizable().scaledToFill() }
                    .clipped()
            }
            #else
            SelfieCameraPreview(source: camera.preview) { point, devicePoint in
                guard canCapture && !isBusy else { return }
                focusPoint = point
                Task { await camera.focus(at: devicePoint) }
            }
            .opacity(sessionReady ? 1 : 0)
            #endif

            Viewfinder()
                .stroke(Sky.viewfinderInk.opacity(isRecording ? 0.15 : 0.35), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .padding(20)
                .allowsHitTesting(false)

            if let focusPoint {
                Circle()
                    .strokeBorder(Sky.onPhoto.opacity(0.85), lineWidth: 1.5)
                    .frame(width: 56, height: 56)
                    .position(focusPoint)
                    .allowsHitTesting(false)
            }

            cardShape.strokeBorder(
                isRecording ? sky.accent.opacity(0.85) : (sky.isDark ? sky.viewfinderBorder : .clear),
                lineWidth: isRecording ? 2.5 : 1
            )
            .allowsHitTesting(false)

            Sky.onPhoto.opacity(flash).allowsHitTesting(false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isRecording ? "Khung ngắm camera trước, đang ghi hình" : "Khung ngắm camera trước")
        .accessibilityHint("Chạm để lấy nét")
        .accessibilityAction(named: "Lấy nét giữa khung") {
            guard canCapture && !isBusy else { return }
            Task { await camera.focus(at: CGPoint(x: 0.5, y: 0.5)) }
        }
        .overlay {
            if interrupted {
                Text("Camera đang tạm gián đoạn")
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .padding(12)
                    .glassPill()
                    .foregroundStyle(sky.ink)
                    .padding(16)
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 8) {
            if let error {
                Text(error)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(sky.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassPill()
            }
            switch flow.phase {
            case .idle, .recording:
                shutterDock
            case .review:
                if let review { reviewActions(review) }
            case .denied:
                SelfieCameraMessage.denied.actions(primary: openSettings, secondary: close)
            case let .unavailable(reason):
                message(for: reason).actions(primary: reason == .sessionFailed ? retrySession : close)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var shutterDock: some View {
        VStack(spacing: 14) {
            Text(flow.recording.map { $0.handsFree ? "Chạm nút dừng để kết thúc sớm" : "Thả tay để dừng" }
                 ?? "Chạm chụp · Giữ quay \(secondsLimit) giây")
                .font(.caption.weight(.medium))
                .foregroundStyle(sky.inkSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .contentTransition(.opacity)
                .accessibilityHidden(true)

            ZStack {
                TimelineView(.animation(paused: !isRecording || flow.recording?.stoppedAt != nil)) { _ in
                    SelfieShutter(progress: flow.recording?.progress(at: now, limit: videoLimit), pressed: flash > 0)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                SelfieShutterButton(
                    isEnabled: canCapture,
                    isRecording: isRecording,
                    secondsLimit: secondsLimit,
                    onTap: shutterTap,
                    onHold: { beginRecording(handsFree: false) },
                    onRelease: { if flow.recording?.handsFree == false { endRecording() } },
                    onHandsFree: { beginRecording(handsFree: true) }
                )
            }
            .frame(width: 88, height: 88)
            .opacity(canCapture ? 1 : 0.45)
        }
    }

    private func reviewActions(_ review: SelfieReview) -> some View {
        let stacked = typeSize >= .accessibility3
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            if stacked { confirmButton(review) }
            SelfieActionButton("Chụp lại", icon: "arrow.counterclockwise", action: retake)
                .accessibilityHint("Bỏ bản vừa chụp và mở lại khung ngắm")
                .accessibilityInputLabels(["Chụp lại"])
                .accessibilityIdentifier("selfie.retake")
                .disabled(exporting)
            if !stacked {
                confirmButton(review)
                    .containerRelativeFrame(.horizontal) { width, _ in max(0, (width - 52) * 5 / 9) }
            }
        }
        .transition(.opacity)
    }

    private func confirmButton(_ review: SelfieReview) -> some View {
        let title = review.video == nil ? "Dùng ảnh" : "Dùng video"
        return SelfieActionButton(exporting ? "Đang lưu…" : title, icon: "checkmark", primary: true, busy: exporting) {
            confirm(review)
        }
        .accessibilityLabel(exporting ? "Đang lưu video" : "\(title) \(review.stamp.action) lúc \(review.stamp.clock)")
        .accessibilityHint(exporting ? "" : "Lưu và quay về màn hình trước")
        .accessibilityInputLabels([title])
        .accessibilityIdentifier("selfie.confirm")
        .disabled(exporting)
    }

    private func message(for reason: SelfieCaptureState.Unavailability) -> SelfieCameraMessage {
        switch reason {
        case .restricted: .restricted
        case .missingCamera: .missing
        case .sessionFailed: .failed
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }

    private func retrySession() {
        flow.reset()
        sessionRevision += 1
    }
}

extension SelfieCaptureView {
    private func handleRuntimeError(_ notification: Notification) {
        let failure = notification.userInfo?[AVCaptureSessionErrorKey] as? NSError
        let context = "AVCaptureSession.runtimeErrorNotification recording=\(isRecording) sessionReady=\(sessionReady)"
        if let failure {
            CameraDiagnostics.log(context, error: failure)
        } else {
            CameraDiagnostics.log("\(context) missing AVCaptureSessionErrorKey")
        }

        guard wantsSession else { return }
        sessionReady = false
        interrupted = false
        abandonCapture()
        if failure?.domain == AVFoundationErrorDomain,
           failure?.code == AVError.Code.mediaServicesWereReset.rawValue, flow.beginSessionRecovery() {
            CameraDiagnostics.log("Restarting session after mediaServicesWereReset", level: .info)
            sessionRevision += 1
        } else {
            flow.makeUnavailable(.sessionFailed)
        }
    }

    private func updateSession() async {
        guard !Task.isCancelled else { return }
        guard wantsSession else {
            sessionReady = false
            await camera.stop()
            return
        }
        #if targetEnvironment(simulator)
        if simulatorImage == nil {
            simulatorImage = SimulatorSelfie.make(isCheckOut: context.isCheckOut)
        }
        sessionReady = true
        #else
        let revision = sessionRevision
        var authorization = AVCaptureDevice.authorizationStatus(for: .video)
        guard authorization != .restricted else {
            flow.makeUnavailable(.restricted)
            return
        }
        guard SelfieCameraSession.hasFrontCamera() else {
            flow.makeUnavailable(.missingCamera)
            return
        }
        if authorization == .notDetermined {
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            authorization = granted ? .authorized : .denied
        }
        guard !Task.isCancelled, wantsSession, revision == sessionRevision else { return }
        switch authorization {
        case .authorized:
            do {
                let isRunning = try await camera.start()
                guard !Task.isCancelled, wantsSession, revision == sessionRevision else { return }
                if !isBusy { flow.reset() }
                if isRunning, flow.finishSessionRecovery() {
                    CameraDiagnostics.log("Session restarted after mediaServicesWereReset", level: .info)
                }
                sessionReady = isRunning
            } catch is CancellationError {
                return
            } catch {
                CameraDiagnostics.log("camera.start()", error: error)
                guard !Task.isCancelled, wantsSession, revision == sessionRevision else { return }
                sessionReady = false
                if case .notRunning? = error as? SelfieCameraSession.Failure {
                    // Let startRunning's runtime notification drive recovery before showing the fallback.
                    try? await Task.sleep(for: .seconds(1))
                    guard !Task.isCancelled, wantsSession, revision == sessionRevision else { return }
                }
                flow.makeUnavailable(.sessionFailed)
            }
        case .denied, .notDetermined:
            flow.deny()
        case .restricted:
            flow.makeUnavailable(.restricted)
        @unknown default:
            flow.makeUnavailable(.restricted)
        }
        #endif
    }

    private func shutterTap() {
        guard canCapture else { return }
        if isRecording {
            endRecording()
        } else if !isBusy {
            let stamp = stamp()
            runCapture("takePhoto") { try await takePhoto(stamp) }
        }
    }

    private func beginRecording(handsFree: Bool) {
        guard canCapture, !isBusy, flow.beginRecording(at: now, handsFree: handsFree) else { return }
        error = nil
        recordCount += 1
        AccessibilityNotification.Announcement("Bắt đầu quay video \(secondsLimit) giây").post()
        #if !targetEnvironment(simulator)
        let stamp = stamp()
        runCapture("recordMovie") { try await recordMovie(stamp) }
        #endif
    }

    private func endRecording() {
        guard flow.endRecording(at: now) else { return }
        #if targetEnvironment(simulator)
        guard let recording = flow.recording else { return }
        let elapsed = recording.elapsed(at: now, limit: videoLimit)
        let stamp = stamp()
        runCapture("simulated recording") {
            if flow.recordingResult(fileDuration: elapsed) == .photo {
                try await takePhoto(stamp)
            } else {
                try await makeSimulatedMovie(stamp, duration: elapsed)
            }
        }
        #else
        Task { await camera.stopMovie() }
        #endif
    }

    private func finishSimulatedRecordingAtLimit() async {
        #if targetEnvironment(simulator)
        guard isRecording else { return }
        do {
            try await Task.sleep(for: videoLimit)
            endRecording()
        } catch {}
        #endif
    }

    private func runCapture(_ event: String, _ capture: @escaping () async throws -> Void) {
        error = nil
        operation = Task {
            defer { operation = nil }
            do {
                try Task.checkCancellation()
                try await capture()
            } catch is CancellationError {
                return
            } catch {
                CameraDiagnostics.log(event, error: error)
                guard !Task.isCancelled, !closing else { return }
                flow.reset()
                report("Không chụp được. Thử lại nhé.")
            }
        }
    }

    private func takePhoto(_ stamp: SelfieCaptureContext.Stamp) async throws {
        shotCount += 1
        flash = reduceMotion ? 0.18 : 0.35
        defer { flash = 0 }
        try await Task.sleep(for: .milliseconds(24))
        withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.18)) { flash = 0 }

        let image: UIImage
        #if targetEnvironment(simulator)
        image = SelfieFraming.cropPhoto(SimulatorSelfie.make(at: stamp.time, isCheckOut: stamp.isCheckOut))
        try await Task.sleep(for: .milliseconds(180))
        #else
        image = try await camera.takePhoto()
        #endif
        try Task.checkCancellation()
        showReview(SelfieReview(stamp: stamp, image: image))
    }

    #if !targetEnvironment(simulator)
    private func recordMovie(_ stamp: SelfieCaptureContext.Stamp) async throws {
        let url = SelfieReview.temporaryMovieURL()
        defer { if review?.video?.url != url { SelfieCaptureCleanup.removeIfTemporary(url) } }
        do {
            try await camera.record(to: url) {
                Task { @MainActor in
                    if flow.recording?.stoppedAt != nil || !canCapture {
                        await camera.stopMovie()
                    }
                }
            }
        } catch {
            try Task.checkCancellation()
            // A release before the first encoded frame can leave no movie at all.
            if let recording = flow.recording, recording.stoppedAt != nil,
               recording.elapsed(at: now, limit: videoLimit) < SelfieCaptureState.minimumVideo {
                try await takePhoto(stamp)
                return
            }
            throw error
        }
        try Task.checkCancellation()
        let duration = try await SelfieReview.movieDuration(url)
        if flow.recordingResult(fileDuration: .seconds(duration)) == .photo {
            try await takePhoto(stamp)
        } else {
            try await showMovie(url, duration: duration, stamp: stamp)
        }
    }
    #endif

    #if targetEnvironment(simulator)
    private func makeSimulatedMovie(_ stamp: SelfieCaptureContext.Stamp, duration: Duration) async throws {
        #if DEBUG
        let url = SelfieReview.temporaryMovieURL()
        defer { if review?.video?.url != url { SelfieCaptureCleanup.removeIfTemporary(url) } }
        try await SimulatorVideo.makeClip(
            to: url,
            durationSeconds: duration / .seconds(1),
            palette: stamp.isCheckOut ? SimulatorVideo.eveningIndigo : SimulatorVideo.warmMorning
        )
        try await showMovie(url, duration: SelfieReview.movieDuration(url), stamp: stamp)
        #else
        try await takePhoto(stamp)
        #endif
    }
    #endif

    private func showMovie(_ url: URL, duration: Double, stamp: SelfieCaptureContext.Stamp) async throws {
        let image = try await VideoProcessor.generateThumbnail(from: url)
        try Task.checkCancellation()
        finishedCount += 1
        showReview(SelfieReview(stamp: stamp, image: image, video: .init(url: url, duration: duration)))
        AccessibilityNotification.Announcement("Đã quay xong, xem lại video").post()
    }

    private func showReview(_ item: SelfieReview) {
        withAnimation(reviewAnimation) {
            review = item
            flow.showReview(item.video == nil ? .photo : .video)
        }
    }

    private var reviewAnimation: Animation { reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.25) }

    private func confirm(_ item: SelfieReview) {
        guard !exporting && !closing else { return }
        acceptedCount += 1
        guard let video = item.video else {
            closing = true
            onConfirm(ConfirmedSelfie(media: .photo(item.image), stamp: item.stamp, preparedVideo: nil))
            return
        }

        exporting = true
        error = nil
        let compact = store.data.compactPhotos
        operation = Task {
            defer {
                if closing && Task.isCancelled { clearReview() }
                exporting = false
                operation = nil
            }
            do {
                let prepared = try await VideoProcessor.export(sourceURL: video.url, compact: compact, cropToSelfie: true)
                guard !Task.isCancelled, !closing else {
                    SelfieCaptureCleanup.removeIfTemporary(prepared.tempURL)
                    return
                }
                closing = true
                onConfirm(ConfirmedSelfie(media: .video(prepared.tempURL), stamp: item.stamp, preparedVideo: prepared))
            } catch {
                guard !Task.isCancelled, !closing else { return }
                CameraDiagnostics.log("Export captured video", error: error)
                report("Không xuất được video. Thử lưu lại hoặc chụp ảnh nhé.")
            }
        }
    }

    private func clearReview() {
        if let url = review?.video?.url { SelfieCaptureCleanup.removeIfTemporary(url) }
        review = nil
    }

    private func retake() {
        guard !exporting else { return }
        retakeCount += 1
        error = nil
        reviewFocused = false
        withAnimation(reviewAnimation) {
            clearReview()
            flow.reset()
        }
    }

    private func report(_ message: String) {
        error = message
        AccessibilityNotification.Announcement(message).post()
    }

    private func abandonCapture() {
        operation?.cancel()
        if isRecording { flow.reset() }
        Task { await camera.stopMovie() }
    }

    private func close() {
        guard !exporting, !closing else { return }
        closing = true
        operation?.cancel()
        Task { await camera.stop() }
        onCancel()
    }

    private func shutDown() {
        closing = true
        operation?.cancel()
        if !exporting { clearReview() }
        Task { await camera.stop() }
    }
}
