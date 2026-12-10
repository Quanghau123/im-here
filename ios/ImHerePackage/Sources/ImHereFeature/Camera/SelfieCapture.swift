import SwiftUI
import UIKit
import AVFoundation
import UniformTypeIdentifiers

/// Kết quả trả về từ camera: ảnh tĩnh hoặc đường dẫn file video tạm vừa quay.
enum CapturedMedia: Sendable {
    case photo(UIImage)
    case video(URL)
}

/// Dọn file tạm do camera picker tạo ra sau khi xuất video xong (không xoá file ngoài thư mục tạm).
enum SelfieCaptureCleanup {
    static func removeIfTemporary(_ url: URL) {
        let tempDir = FileManager.default.temporaryDirectory.standardizedFileURL.path(percentEncoded: false)
        let target = url.standardizedFileURL.path(percentEncoded: false)
        guard target.hasPrefix(tempDir) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

/// Nguồn zoom cho màn camera (M2).
struct CameraZoomSource {
    let id: String
    let namespace: Namespace.ID
}

extension View {
    /// Chụp ảnh hoặc quay video ngắn (tối đa 3 giây): máy thật mở camera trước và trả kết quả sau `onDismiss` (P1-2);
    /// simulator trả ngay ảnh giả.
    func selfieCapture(
        isPresented: Binding<Bool>,
        isCheckOut: Bool = false,
        zoomSource: CameraZoomSource? = nil,
        onCapture: @escaping (CapturedMedia) -> Void,
        onCancel: @escaping () -> Void = {}
    ) -> some View {
        modifier(
            SelfieCaptureModifier(
                isPresented: isPresented,
                isCheckOut: isCheckOut,
                zoomSource: zoomSource,
                onCapture: onCapture,
                onCancel: onCancel
            )
        )
    }
}

#if targetEnvironment(simulator)

private struct SelfieCaptureModifier: ViewModifier {
    @Binding var isPresented: Bool
    let isCheckOut: Bool
    let zoomSource: CameraZoomSource?
    let onCapture: (CapturedMedia) -> Void
    let onCancel: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { _, presented in
                guard presented else { return }
                onCapture(.photo(SimulatorSelfie.make(isCheckOut: isCheckOut)))
                isPresented = false
            }
    }
}

#else

private struct SelfieCaptureModifier: ViewModifier {
    @Binding var isPresented: Bool
    let isCheckOut: Bool
    let zoomSource: CameraZoomSource?
    let onCapture: (CapturedMedia) -> Void
    let onCancel: () -> Void

    @State private var showsDeniedAlert = false
    /// Giữ kết quả tạm để chỉ chèn vào store khi `fullScreenCover` đã đóng xong (P1-2).
    @State private var pendingMedia: CapturedMedia?
    @Environment(\.openURL) private var openURL

    /// Chỉ hiện camera khi đã được bật và không bị chặn quyền camera.
    /// Quyền micro bị từ chối vẫn cho mở camera và quay video không tiếng.
    private var pickerBinding: Binding<Bool> {
        Binding(
            get: { isPresented && !showsDeniedAlert && !Self.cameraBlocked },
            set: { isPresented = $0 }
        )
    }

    private static var cameraBlocked: Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied, .restricted: true
        default: false
        }
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { _, presented in
                guard presented else { return }
                switch AVCaptureDevice.authorizationStatus(for: .video) {
                case .denied, .restricted:
                    isPresented = false
                    showsDeniedAlert = true
                    onCancel()
                default:
                    break  // fullScreenCover bên dưới tự hiện theo `isPresented`.
                }
            }
            .fullScreenCover(isPresented: pickerBinding, onDismiss: handleDismiss) {
                cameraContent
            }
            .alert("Cần quyền camera", isPresented: $showsDeniedAlert) {
                Button("Mở Cài đặt") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                Button("Để sau", role: .cancel) {}
            } message: {
                Text("Bật camera cho imin trong Cài đặt để chụp ảnh hoặc quay video có mặt.")
            }
    }

    @ViewBuilder
    private var cameraContent: some View {
        let picker = CameraPicker(
            onCapture: { media in
                pendingMedia = media
                isPresented = false
            },
            onCancel: {
                if case let .video(url) = pendingMedia {
                    SelfieCaptureCleanup.removeIfTemporary(url)
                }
                pendingMedia = nil
                isPresented = false
            }
        )
        .ignoresSafeArea()

        if let zoomSource {
            picker.navigationTransition(.zoom(sourceID: zoomSource.id, in: zoomSource.namespace))
        } else {
            picker
        }
    }

    private func handleDismiss() {
        if let media = pendingMedia {
            pendingMedia = nil
            onCapture(media)
        } else {
            onCancel()
        }
    }
}

private struct CameraPicker: UIViewControllerRepresentable {
    let onCapture: (CapturedMedia) -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        let available = Set(UIImagePickerController.availableMediaTypes(for: .camera) ?? [])
        let desired = [UTType.image.identifier, UTType.movie.identifier].filter { available.contains($0) }
        if !desired.isEmpty {
            picker.mediaTypes = desired
        }
        picker.cameraDevice = .front
        picker.cameraCaptureMode = .photo
        picker.videoMaximumDuration = VideoProcessor.maxDurationSeconds
        picker.videoQuality = .typeHigh
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onCapture: onCapture, onCancel: onCancel)
    }

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onCapture: (CapturedMedia) -> Void
        private let onCancel: () -> Void

        init(onCapture: @escaping (CapturedMedia) -> Void, onCancel: @escaping () -> Void) {
            self.onCapture = onCapture
            self.onCancel = onCancel
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let sourceURL = info[.mediaURL] as? URL {
                // Chuyển sang file tạm riêng để hệ thống không dọn mất khi picker đóng (chuyển, không chép: khỏi để lại bản gốc).
                let ext = sourceURL.pathExtension.isEmpty ? "mov" : sourceURL.pathExtension
                let stagedURL = FileManager.default.temporaryDirectory
                    .appending(path: "imhere-capture-\(UUID().uuidString).\(ext)", directoryHint: .notDirectory)
                do {
                    try FileManager.default.moveItem(at: sourceURL, to: stagedURL)
                    onCapture(.video(stagedURL))
                } catch {
                    onCapture(.video(sourceURL))
                }
            } else if let image = info[.originalImage] as? UIImage {
                onCapture(.photo(image))
            } else {
                onCancel()
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onCancel()
        }
    }
}

#endif
