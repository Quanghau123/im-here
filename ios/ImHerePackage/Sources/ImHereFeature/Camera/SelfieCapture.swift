import SwiftUI
import UIKit
import AVFoundation

/// Nguồn zoom cho màn camera (M2).
struct CameraZoomSource {
    let id: String
    let namespace: Namespace.ID
}

extension View {
    /// Chụp selfie: máy thật mở camera trước và trả ảnh sau `onDismiss` (P1-2); simulator trả ngay ảnh giả.
    func selfieCapture(
        isPresented: Binding<Bool>,
        isCheckOut: Bool = false,
        zoomSource: CameraZoomSource? = nil,
        onCapture: @escaping (UIImage) -> Void,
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
    let onCapture: (UIImage) -> Void
    let onCancel: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { _, presented in
                guard presented else { return }
                onCapture(SimulatorSelfie.make(isCheckOut: isCheckOut))
                isPresented = false
            }
    }
}

#else

private struct SelfieCaptureModifier: ViewModifier {
    @Binding var isPresented: Bool
    let isCheckOut: Bool
    let zoomSource: CameraZoomSource?
    let onCapture: (UIImage) -> Void
    let onCancel: () -> Void

    @State private var showsDeniedAlert = false
    /// Giữ ảnh tạm để chỉ chèn vào store khi `fullScreenCover` đã đóng xong (P1-2).
    @State private var pendingImage: UIImage?
    @Environment(\.openURL) private var openURL

    /// Chỉ hiện camera khi đã được bật và không bị chặn quyền.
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
                Text("Bật camera cho I'm here trong Cài đặt để selfie có mặt.")
            }
    }

    @ViewBuilder
    private var cameraContent: some View {
        let picker = CameraPicker(
            onCapture: { image in
                pendingImage = image
                isPresented = false
            },
            onCancel: {
                pendingImage = nil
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
        if let image = pendingImage {
            pendingImage = nil
            onCapture(image)
        } else {
            onCancel()
        }
    }
}

private struct CameraPicker: UIViewControllerRepresentable {
    let onCapture: (UIImage) -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraDevice = .front
        picker.cameraCaptureMode = .photo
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
        private let onCapture: (UIImage) -> Void
        private let onCancel: () -> Void

        init(onCapture: @escaping (UIImage) -> Void, onCancel: @escaping () -> Void) {
            self.onCapture = onCapture
            self.onCancel = onCancel
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                onCapture(image)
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
