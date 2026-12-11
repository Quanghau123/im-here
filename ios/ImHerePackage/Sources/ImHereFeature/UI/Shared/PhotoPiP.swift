import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

enum PhotoPiPStyle {
    case camera, review, card, cell, detail

    var fraction: CGFloat { self == .card || self == .cell ? 0.30 : 0.28 }
    var inset: CGFloat {
        switch self {
        case .cell: 4
        case .card: 12
        default: 14
        }
    }

    var stroke: CGFloat {
        switch self {
        case .cell: 1
        case .card: 1.5
        default: 2
        }
    }

    func radius(at corner: PiPCorner) -> CGFloat {
        switch self {
        case .cell: 4
        case .card: 16
        case .review, .detail: corner == .bottomLeading ? 16 : 18
        case .camera: 18
        }
    }

    func rect(in size: CGSize, corner: PiPCorner) -> CGRect {
        let corner: PiPCorner = self == .cell ? .topTrailing : corner
        let width = size.width * fraction
        let height = width / SelfieFraming.aspectRatio
        let bottom: CGFloat = switch self {
        case .card: 54
        case .review, .detail: corner == .bottomLeading ? 56 : inset
        default: inset
        }
        return CGRect(
            x: corner.isTrailing ? size.width - inset - width : inset,
            y: corner.isBottom ? max(inset, size.height - bottom - height) : inset,
            width: width, height: height
        )
    }
}

struct PhotoPiPFrame<Content: View>: View {
    let style: PhotoPiPStyle
    let corner: PiPCorner
    var showsSwap = false
    var lifted = false
    @ViewBuilder let content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: style.radius(at: corner))
        Color.clear
            .overlay { content }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(Sky.onPhoto.opacity(0.92), lineWidth: style.stroke)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .bottomTrailing) {
                if showsSwap {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Sky.onPhoto)
                        .frame(width: 20, height: 20)
                        .background(Sky.photoScrim.opacity(0.67), in: .circle)
                        .padding(7)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .shadow(
                color: .black.opacity(lifted ? 0.38 : style == .detail ? 0.35 : 0.28),
                radius: lifted ? 16 : style == .cell ? 0 : style == .card ? 6 : style == .detail ? 12 : 10,
                y: lifted ? 8 : style == .cell ? 0 : style == .card ? 3 : style == .detail ? 5 : 4
            )
            .contentShape(shape)
    }
}

struct PlacedPhotoPiP<Content: View>: View {
    let style: PhotoPiPStyle
    let corner: PiPCorner
    var showsSwap = false
    var swapped = false
    @ViewBuilder let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let animatesSwap = style == .detail && !reduceMotion
        GeometryReader { geometry in
            let rect = style.rect(in: geometry.size, corner: corner)
            PhotoPiPFrame(style: style, corner: corner, showsSwap: showsSwap) { content }
                .frame(width: rect.width, height: rect.height)
                .modifier(PiPSwapMotion(trigger: swapped, enabled: animatesSwap, duration: 0.35, bounce: 0.12))
                .position(x: rect.midX, y: rect.midY)
        }
    }
}

struct PiPSwapMotion: ViewModifier {
    let trigger: Bool
    let enabled: Bool
    let duration: Double
    let bounce: Double

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(1), trigger: trigger) { view, scale in
            view.scaleEffect(enabled ? scale : 1)
        } keyframes: { _ in
            MoveKeyframe(0.94)
            SpringKeyframe(1, duration: duration, spring: .init(duration: duration, bounce: bounce))
        }
    }
}

struct BackCameraBadge: View {
    var small = false

    var body: some View {
        Image(systemName: "mountain.2.fill")
            .font(.system(size: small ? 8.5 : 12, weight: .semibold))
            .foregroundStyle(Sky.onPhoto)
            .frame(width: small ? 16 : 26, height: small ? 16 : 26)
            .background(Sky.photoScrim.opacity(0.6), in: .circle)
            .accessibilityHidden(true)
    }
}

struct DualPhotoShare: Transferable {
    let primary: URL
    let secondary: URL
    let corner: PiPCorner
    let displaySize: CGSize

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .jpeg) { try $0.jpeg() }
    }

    func jpeg() throws -> Data {
        guard let mainImage = UIImage(contentsOfFile: primary.path(percentEncoded: false)),
              let insetImage = UIImage(contentsOfFile: secondary.path(percentEncoded: false)) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let size = displaySize.width > 0 && displaySize.height > 0
            ? displaySize : CGSize(width: 340, height: 340 / SelfieFraming.aspectRatio)
        let pixels = max(mainImage.size.height * mainImage.scale, insetImage.size.height * insetImage.scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = max(1, pixels / size.height)
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.9) { context in
            draw(mainImage, filling: CGRect(origin: .zero, size: size), in: context.cgContext)
            let pip = PhotoPiPStyle.detail.rect(in: size, corner: corner)
            let radius = PhotoPiPStyle.detail.radius(at: corner)
            context.cgContext.saveGState()
            context.cgContext.setShadow(offset: CGSize(width: 0, height: 5), blur: 12,
                                        color: UIColor.black.withAlphaComponent(0.35).cgColor)
            UIColor.black.setFill()
            UIBezierPath(roundedRect: pip, cornerRadius: radius).fill()
            context.cgContext.restoreGState()
            context.cgContext.saveGState()
            UIBezierPath(roundedRect: pip, cornerRadius: radius).addClip()
            draw(insetImage, filling: pip, in: context.cgContext)
            context.cgContext.restoreGState()

            UIColor.white.withAlphaComponent(0.92).setStroke()
            let border = UIBezierPath(roundedRect: pip.insetBy(dx: 1, dy: 1), cornerRadius: radius - 1)
            border.lineWidth = 2
            border.stroke()
        }
    }

    private func draw(_ image: UIImage, filling rect: CGRect, in context: CGContext) {
        let scale = max(rect.width / image.size.width, rect.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        context.saveGState()
        context.clip(to: rect)
        image.draw(in: CGRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2,
                              width: size.width, height: size.height))
        context.restoreGState()
    }
}
