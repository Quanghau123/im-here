import SwiftUI

/// Dấu hiệu nhỏ ở góc ảnh khi ngày có clip video. Luôn ẩn với VoiceOver vì nhãn thẻ đã đọc "video".
struct VideoBadge: View {
    enum Style {
        case cell
        case card
    }

    let style: Style

    var body: some View {
        let iconSize: CGFloat = style == .cell ? 7.5 : 11
        let diameter: CGFloat = style == .cell ? 16 : 26
        Image(systemName: "play.fill")
            .resizable()
            .scaledToFit()
            .frame(width: iconSize, height: iconSize)
            .foregroundStyle(Sky.onPhoto)
            .offset(x: 0.5)
            .frame(width: diameter, height: diameter)
            .background(Sky.photoScrim.opacity(0.6), in: .circle)
            .accessibilityHidden(true)
    }
}
