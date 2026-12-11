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

    static func makeRearScene() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            func fill(_ rgb: UInt32, _ rect: CGRect, radius: CGFloat = 0) {
                UIColor(
                    red: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                    blue: CGFloat(rgb & 255) / 255, alpha: 1
                ).setFill()
                UIBezierPath(roundedRect: rect, cornerRadius: radius).fill()
            }

            fill(0xE7DFD0, CGRect(origin: .zero, size: size))
            fill(0xFBF7EE, CGRect(x: 90, y: 132, width: 494, height: 606), radius: 27)
            fill(0x8DC1EB, CGRect(x: 114, y: 156, width: 446, height: 558), radius: 15)
            UIColor(red: 0.81, green: 0.89, blue: 0.96, alpha: 1).setFill()
            context.cgContext.fillEllipse(in: CGRect(x: 148, y: 245, width: 220, height: 77))
            context.cgContext.fillEllipse(in: CGRect(x: 320, y: 460, width: 190, height: 62))
            fill(0xFBF7EE, CGRect(x: 325, y: 151, width: 22, height: 566))
            fill(0xFBF7EE, CGRect(x: 113, y: 401, width: 448, height: 21))
            fill(0xC8BBA6, CGRect(x: 632, y: 275, width: 164, height: 249), radius: 16)
            fill(0xF8F1E6, CGRect(x: 646, y: 289, width: 136, height: 221), radius: 9)
            UIColor(red: 0.95, green: 0.67, blue: 0.52, alpha: 1).setFill()
            context.cgContext.fillEllipse(in: CGRect(x: 680, y: 334, width: 67, height: 67))
            let mountain = UIBezierPath()
            mountain.move(to: CGPoint(x: 650, y: 482))
            mountain.addLine(to: CGPoint(x: 700, y: 415))
            mountain.addLine(to: CGPoint(x: 733, y: 448))
            mountain.addLine(to: CGPoint(x: 761, y: 420))
            mountain.addLine(to: CGPoint(x: 777, y: 482))
            mountain.close()
            UIColor(red: 0.44, green: 0.59, blue: 0.44, alpha: 1).setFill()
            mountain.fill()
            fill(0xC89E75, CGRect(x: 0, y: 813, width: size.width, height: 387))
            fill(0xB5845F, CGRect(x: 0, y: 1090, width: size.width, height: 110))
            fill(0x30354D, CGRect(x: 200, y: 590, width: 432, height: 285), radius: 28)
            fill(0x474F6B, CGRect(x: 222, y: 612, width: 388, height: 238), radius: 14)
            fill(0xB6BCD0, CGRect(x: 174, y: 868, width: 484, height: 21), radius: 10)
            fill(0x8DB8E9, CGRect(x: 250, y: 654, width: 155, height: 15), radius: 7)
            fill(0xD3A48D, CGRect(x: 250, y: 694, width: 251, height: 15), radius: 7)
            fill(0x8BB79A, CGRect(x: 250, y: 734, width: 187, height: 15), radius: 7)
            fill(0xF6EDD9, CGRect(x: 176, y: 964, width: 274, height: 117), radius: 18)
            fill(0xD8CDB9, CGRect(x: 207, y: 1004, width: 187, height: 10), radius: 5)
            fill(0xF7F1E4, CGRect(x: 654, y: 875, width: 125, height: 108), radius: 22)
            fill(0x79503A, CGRect(x: 662, y: 880, width: 109, height: 24), radius: 12)
        }
    }
}
