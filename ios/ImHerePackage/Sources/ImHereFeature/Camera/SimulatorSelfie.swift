import UIKit

/// Ảnh selfie giả vẽ bằng code, chỉ để thử luồng chụp trên simulator (không có camera).
enum SimulatorSelfie {
    static let size = CGSize(width: 900, height: 1200)

    /// Bảng màu ấm cho ảnh vào làm, xoay vòng theo ngày để lưới mặt có nhịp rõ (P2-25).
    private static let checkInPalettes: [[(CGFloat, CGFloat, CGFloat)]] = [
        [(0xF2, 0x6B, 0x33), (0xE9, 0x6F, 0x7E), (0x5B, 0x4B, 0x9E)],
        [(0xF5, 0x9E, 0x3B), (0xEA, 0x6A, 0x68), (0x8A, 0x4F, 0x8F)],
        [(0xE8, 0x78, 0x5A), (0xD9, 0x6B, 0x91), (0x4D, 0x5C, 0x96)],
        [(0xF0, 0x88, 0x49), (0xD7, 0x79, 0x6B), (0x6B, 0x53, 0x8C)],
        [(0xDF, 0x6E, 0x54), (0xE2, 0x8A, 0x6A), (0x7B, 0x4D, 0x7E)],
    ]

    /// Bảng màu tím / xanh đêm cho ảnh ra về để dễ nhận ra xấp 2 tấm.
    private static let checkOutPalettes: [[(CGFloat, CGFloat, CGFloat)]] = [
        [(0x2E, 0x34, 0x78), (0x52, 0x3E, 0x8C), (0x1B, 0x20, 0x4A)],
        [(0x22, 0x4A, 0x7A), (0x48, 0x41, 0x88), (0x18, 0x24, 0x48)],
        [(0x3B, 0x32, 0x7C), (0x62, 0x44, 0x8E), (0x1E, 0x1D, 0x4C)],
        [(0x26, 0x44, 0x6E), (0x3D, 0x54, 0x8C), (0x1A, 0x23, 0x42)],
    ]

    static func make(at date: Date = .now, isCheckOut: Bool = false) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)

        let day = Calendar.current.component(.day, from: date)
        let tilt = CGFloat(day % 5) * 0.22
        let palettes = isCheckOut ? checkOutPalettes : checkInPalettes
        let palette = palettes[day % palettes.count]

        return renderer.image { context in
            let cg = context.cgContext
            let rect = CGRect(origin: .zero, size: size)

            let colors = palette.map { rgb in
                UIColor(red: rgb.0 / 255, green: rgb.1 / 255, blue: rgb.2 / 255, alpha: 1).cgColor
            }
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors as CFArray,
                locations: [0, 0.5, 1]
            ) {
                cg.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: isCheckOut ? size.width : 0, y: 0),
                    end: CGPoint(x: size.width * tilt, y: size.height),
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            } else {
                UIColor.systemOrange.setFill()
                cg.fill(rect)
            }

            // Đầu + vai cách điệu: kem ấm cho ảnh vào, tím nhạt mát cho ảnh ra về.
            let silhouette = isCheckOut
                ? UIColor(red: 0.88, green: 0.86, blue: 0.98, alpha: 1)
                : UIColor(red: 1.0, green: 0.93, blue: 0.84, alpha: 1)
            silhouette.setFill()

            let headOffsetX: CGFloat = isCheckOut ? 24 : CGFloat((day % 3) - 1) * 18
            let headRadius: CGFloat = 170
            let headCenter = CGPoint(x: size.width / 2 + headOffsetX, y: 430)
            cg.fillEllipse(in: CGRect(
                x: headCenter.x - headRadius,
                y: headCenter.y - headRadius,
                width: headRadius * 2,
                height: headRadius * 2
            ))
            let shoulders = CGRect(x: size.width / 2 + headOffsetX - 330, y: 640, width: 660, height: 720)
            UIBezierPath(roundedRect: shoulders, cornerRadius: 330).fill()
        }
    }
}
