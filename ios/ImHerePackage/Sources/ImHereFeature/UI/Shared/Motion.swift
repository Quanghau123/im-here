import SwiftUI

/// Token chuyển động (DESIGN.md mục 3, đối chiếu audit M1–M14 + Ra về).
enum Motion {
    // M1: Giữ để có mặt / ra về
    static let hold = Animation.linear(duration: 1)
    static let press = Animation.snappy(duration: 0.25)
    static let holdPop = Animation.spring(duration: 0.35, bounce: 0.3)
    static let release = Animation.spring(duration: 0.35, bounce: 0.2)
    static let holdLightHapticDelay: Duration = .milliseconds(120)

    // P1-1: Viền thành công mờ đi thay vì chạy ngược
    static let borderFade = Animation.easeOut(duration: 0.2)

    // M3: Ảnh lấp thẻ
    static let reveal = Animation.spring(duration: 0.6, bounce: 0.15)
    static let reducedReveal = Animation.easeInOut(duration: 0.25)

    // M4: Nhịp có mặt → dòng trạng thái → streak tăng
    static let statusDelay: Duration = .milliseconds(150)
    static let streakDelayFromStatus: Duration = .milliseconds(200)
    static let streakIncrement = Animation.spring(duration: 0.5, bounce: 0.2)
    static let firstCheckInPromptDelay: Duration = .seconds(1.2)
    static let flameFillDelay = statusDelay + streakDelayFromStatus
    static let flameFill = Animation.spring(duration: 0.55, bounce: 0.22)
    static let reducedFlameFill = Animation.easeInOut(duration: 0.25)

    // M7: Đổi chế độ bầu trời trong Cài đặt
    static let skyModeChange = Animation.easeInOut(duration: 0.8)

    // M8: Số thống kê & giờ lớn đổi trạng thái
    static let numericSmooth = Animation.smooth(duration: 0.4)

    // M10: Nhấn ô Lịch sử / thẻ ảnh
    static let buttonPress = Animation.snappy(duration: 0.2)

    // M13: Nghỉ / tăng ca
    static let stateChange = Animation.smooth(duration: 0.35)
    static let reducedStateChange = Animation.easeInOut(duration: 0.2)

    // M14: SkyPicker / WeekdayPicker
    static let pickerSelect = Animation.snappy(duration: 0.2)

    // Ra về: giữ ảnh trên đỉnh rồi chia bài lùi ra sau
    static let checkOutPreviewHold: Duration = .seconds(0.8)
    static let checkOutDealOutDuration: TimeInterval = 0.25
    static let checkOutDealBackDuration: TimeInterval = 0.45
    static let checkOutDealBackBounce: Double = 0.2
    static let reducedCheckOutSwap = Animation.easeInOut(duration: 0.3)

    // Xem lớn: lật xấp thẻ
    static let flipFlyOut = Animation.spring(duration: 0.35, bounce: 0)
    static let flipReturn = Animation.spring(duration: 0.5, bounce: 0.15)
    static let flipCancel = Animation.snappy
    static let reducedFlip = Animation.easeInOut(duration: 0.25)

    // Phản hồi có mặt / ra về (Sunburst Ripple + Companion Hop, ≤ 1.1s)
    static let sunburstDuration: TimeInterval = 1.05
    static let sunburstRingDuration: TimeInterval = 0.72
    static let companionHopDuration: TimeInterval = 0.72
    static let companionJoyHold: Duration = .milliseconds(1050)
    static let reducedCelebrationDuration: TimeInterval = 0.35

    // Nhịp thở vòng chờ & chớp mắt hiếm của Đốm
    static let waitingHaloPulse = Animation.easeInOut(duration: 3.4).repeatForever(autoreverses: true)
    static let companionBlinkWait: TimeInterval = 4.8
    static let companionBlinkClose: TimeInterval = 0.07
    static let companionBlinkOpen: TimeInterval = 0.12

    static func reveal(reduceMotion: Bool) -> Animation {
        reduceMotion ? reducedReveal : reveal
    }

    static func stateChange(reduceMotion: Bool) -> Animation {
        reduceMotion ? reducedStateChange : stateChange
    }

    /// M3: Ảnh vào từ blur 12 + scale 1.08 + opacity; ra bằng opacity; Reduce Motion chỉ crossfade.
    static func revealTransition(reduceMotion: Bool) -> AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .asymmetric(
            insertion: AnyTransition(PhotoRevealInsertionTransition()),
            removal: .opacity
        )
    }

    /// M13: Thẻ đổi giữa nghỉ / khung ngắm bằng blurReplace; Reduce Motion chỉ opacity.
    @MainActor static func stateTransition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : AnyTransition(.blurReplace)
    }
}

/// Hiệu ứng ảnh hiện dần: blur 12→0, scale 1.08→1, opacity 0→1 (M3).
private struct PhotoRevealInsertionTransition: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .scaleEffect(phase.isIdentity ? 1 : 1.08)
            .blur(radius: phase.isIdentity ? 0 : 12)
            .opacity(phase.isIdentity ? 1 : 0)
    }
}

/// P2-19 / M10: Phản hồi nhấn dùng chung cho ô Lịch sử và thẻ ảnh.
struct PressScaleButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.8 : 1)
            .animation(Motion.buttonPress, value: configuration.isPressed)
    }
}

/// Kích thước hình khối và thông số thẻ xếp chồng dùng chung.
enum Metrics {
    static let cardSize = CGSize(width: 216, height: 308)
    static let cardSpacing: CGFloat = 14
    static let cardCorner: CGFloat = 32
    static let cellCorner: CGFloat = 10
    static let rhythmCardCorner: CGFloat = 26
    static let summaryCardCorner: CGFloat = 26
    static let monthCardPadding: CGFloat = 12
    /// Bo góc đồng tâm: 10pt (ô lưới) + 12pt (padding) = 22pt.
    static let monthCardCorner: CGFloat = cellCorner + monthCardPadding

    // Thẻ xếp chồng — thẻ hôm nay & cuộn phim
    static let stackCardOffset = CGSize(width: 10, height: -6)
    static let stackCardReducedOffset = CGSize(width: 6, height: 0)
    static let stackCardRotation: Double = 7
    static let stackCardScale: CGFloat = 0.94

    // Thẻ xếp chồng — ô Lịch sử
    static let stackCellInset: CGFloat = 3
    static let stackCellBackScale: CGFloat = 0.9
    static let stackCellBackRotation: Double = 6
    static let stackCellBackOffset = CGSize(width: 2, height: -2)
}
