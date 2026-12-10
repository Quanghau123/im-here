import UIKit

enum SelfieFraming {
    static let aspectRatio: CGFloat = 7 / 10

    /// Multiples of 14 × 20 give an exact 7:10 frame with even dimensions for H.264.
    static func outputSize(fitting source: CGSize, maxHeight: CGFloat) -> CGSize {
        let units = floor(min(source.width / 14, source.height / 20, maxHeight / 20))
        return CGSize(width: units * 14, height: units * 20)
    }

    static func aspectFill(from source: CGRect, to output: CGSize) -> CGAffineTransform {
        let scale = max(output.width / source.width, output.height / source.height)
        return CGAffineTransform(scaleX: scale, y: scale)
            .concatenating(CGAffineTransform(
                translationX: output.width / 2 - source.midX * scale,
                y: output.height / 2 - source.midY * scale
            ))
    }

    static func cropPhoto(_ image: UIImage) -> UIImage {
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let size = outputSize(fitting: pixels, maxHeight: 1600)
        guard size.width > 0, size.height > 0 else { return image }
        let source = CGRect(origin: .zero, size: image.size)
        let destination = source.applying(aspectFill(from: source, to: size))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        // Drawing applies the camera's EXIF rotation and mirror before JPEG encoding later.
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: destination)
        }
    }
}
