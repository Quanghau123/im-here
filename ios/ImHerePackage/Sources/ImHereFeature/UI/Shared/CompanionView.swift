import SwiftUI

/// Linh vật người dùng chọn trong Cài đặt, lưu ở `@AppStorage(Companion.storageKey)`.
enum Companion: String, CaseIterable, Identifiable, Sendable {
    case off
    case dom
    case cloud
    case sparrow
    case cat
    case panda

    static let storageKey = "companion"

    var id: Self { self }

    var title: String {
        switch self {
        case .off: "Không có"
        case .dom: "Đốm"
        case .cloud: "Mây"
        case .sparrow: "Sẻ"
        case .cat: "Miu"
        case .panda: "Gấu Ú"
        }
    }

    var isVisible: Bool { self != .off }
}

/// Biểu cảm của linh vật "Đốm".
enum CompanionMood: Equatable, Sendable {
    /// Ngồi chờ vào làm ban ngày/sáng sớm/hoàng hôn.
    case waiting
    /// Đậu vui vẻ trên mép thẻ selfie sau khi có mặt.
    case happy
    /// Nhắm mắt cười `^ ◡ ^` khi vừa check-in hoặc đội vương miện tháng trọn vẹn.
    case joy
    /// Ngủ yên ban đêm trong vòng 68pt khi chưa vào.
    case sleeping

    /// Biểu cảm trong vòng 68pt khi chưa có mặt: ban đêm ngủ, ban ngày chờ.
    static func forWaiting(sky: Sky) -> CompanionMood {
        sky.isDark ? .sleeping : .waiting
    }
}

/// Câu chào theo khung trời và câu khen ấm của Đốm ở chân màn Hôm nay (hàm thuần, dễ test).
enum TodayFooterCopy {
    /// Câu khen ấm của Đốm khi đã có mặt / đã ra về.
    static func praise(state: TodayState, minutesFromStart: Int?) -> String? {
        switch state.kind {
        case .checkedIn:
            guard let minutes = minutesFromStart else {
                return "Có mặt là được rồi"
            }
            if minutes < 0 {
                return "Sớm \(DayText.duration(minutes: minutes)), đỉnh quá!"
            }
            if minutes == 0 {
                return "Đúng giờ chuẩn chỉnh!"
            }
            return "Có mặt là được rồi"
        case .checkedOut:
            return minutesFromStart == nil ? "Đã ra về, nghỉ ngơi nhé!" : "Trọn vẹn một ngày, nghỉ ngơi nhé!"
        default:
            return nil
        }
    }

    /// Pill chân màn khi không có nút hành động phụ: ưu tiên câu khen khi đã vào/đã ra, ngược lại lời chào theo khung trời.
    static func footerLine(state: TodayState, minutesFromStart: Int?, sky: Sky, bestStreak: Int) -> String {
        let lead = praise(state: state, minutesFromStart: minutesFromStart) ?? sky.greeting
        guard bestStreak > 0 else { return lead }
        return "\(lead) · Kỷ lục \(bestStreak) ngày"
    }
}

/// Linh vật "Đốm" (giọt nắng/mây vector thuần SwiftUI `Shape`, không ảnh ngoài, ≤ 56pt).
/// Luôn ẩn khỏi VoiceOver (`accessibilityHidden(true)`) và không nhận chạm (`allowsHitTesting(false)`).
struct CompanionView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(Companion.storageKey) private var storedKind = Companion.dom

    let sky: Sky
    let mood: CompanionMood
    var size: CGFloat = 44
    var hasCrown: Bool = false
    var isPerched: Bool = false
    var hopTrigger: Int = 0
    /// Ép một linh vật cụ thể (ô xem trước trong Cài đặt); mặc định theo lựa chọn đã lưu.
    var kind: Companion?
    var isStatic = false

    private var isCloud: Bool { (kind ?? storedKind) == .cloud }
    private var bodyShape: AnyShape { isCloud ? AnyShape(CloudBodyShape()) : AnyShape(CompanionBodyShape()) }

    private enum BlinkPhase: CaseIterable {
        case openHold
        case openPreBlink
        case closed

        var eyeScaleY: CGFloat {
            self == .closed ? 0.12 : 1.0
        }
    }

    private struct HopValues {
        var offsetY: CGFloat = 0
        var scaleX: CGFloat = 1
        var scaleY: CGFloat = 1
    }

    private var shouldBlink: Bool {
        !isStatic && !reduceMotion && (mood == .waiting || mood == .happy)
    }

    var body: some View {
        let width = size
        let height = size * (60.0 / 64.0)

        Group {
            if isStatic || reduceMotion {
                characterBody(width: width, height: height)
            } else {
                hoppingCharacter(width: width, height: height)
            }
        }
        .frame(width: width, height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func hoppingCharacter(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            characterBody(width: width, height: height)
                .keyframeAnimator(initialValue: HopValues(), trigger: hopTrigger) { content, val in
                    content
                        .scaleEffect(x: val.scaleX, y: val.scaleY, anchor: .bottom)
                        .offset(y: val.offsetY)
                } keyframes: { _ in
                    KeyframeTrack(\.offsetY) {
                        CubicKeyframe(4, duration: Motion.companionHopDuration * 0.22)
                        SpringKeyframe(-18, duration: Motion.companionHopDuration * 0.34, spring: .init(duration: 0.28, bounce: 0.35))
                        SpringKeyframe(0, duration: Motion.companionHopDuration * 0.44, spring: .init(duration: 0.34, bounce: 0.25))
                    }
                    KeyframeTrack(\.scaleX) {
                        CubicKeyframe(1.12, duration: Motion.companionHopDuration * 0.22)
                        CubicKeyframe(0.92, duration: Motion.companionHopDuration * 0.34)
                        SpringKeyframe(1.0, duration: Motion.companionHopDuration * 0.44)
                    }
                    KeyframeTrack(\.scaleY) {
                        CubicKeyframe(0.86, duration: Motion.companionHopDuration * 0.22)
                        CubicKeyframe(1.10, duration: Motion.companionHopDuration * 0.34)
                        SpringKeyframe(1.0, duration: Motion.companionHopDuration * 0.44)
                    }
                }

            if hopTrigger > 0 {
                CompanionHopSparks(trigger: hopTrigger)
                    .frame(width: width * 1.4, height: height)
                    .offset(y: -height * 0.48)
            }
        }
    }

    @ViewBuilder
    private func characterBody(width: CGFloat, height: CGFloat) -> some View {
        let selected = kind ?? storedKind
        switch selected {
        case .off:
            EmptyView()
        case .dom, .cloud:
            originalCharacter(width: width, height: height)
        case .sparrow, .cat, .panda:
            let artwork = CompanionArtwork(kind: selected, sky: sky, mood: mood, hasCrown: hasCrown, isPerched: isPerched)
            ZStack {
                Canvas { context, size in
                    artwork.draw(in: context, size: size)
                }
                blinkingEyes(
                    Canvas { context, size in artwork.drawEyes(in: context, size: size) },
                    anchor: UnitPoint(x: 0.5, y: 31.5 / 60)
                )
            }
            .frame(width: width, height: height)
            .rotationEffect(.degrees(artwork.tilt), anchor: UnitPoint(x: 0.5, y: 35.0 / 60))
        }
    }

    private func originalCharacter(width: CGFloat, height: CGFloat) -> some View {
        let sx = width / 64.0
        let sy = height / 60.0

        return ZStack {
            // Điểm nhấn trên đỉnh đầu: vương miện (tháng trọn vẹn) / trăng nhỏ (đêm) / hạt nắng (ngày)
            if hasCrown {
                CompanionCrownShape()
                    .fill(Sky.companionCrownFill)
                    .overlay {
                        CompanionCrownShape()
                            .stroke(Sky.companionCrownStroke, style: StrokeStyle(lineWidth: max(1, 1.2 * sx), lineJoin: .round))
                    }
            } else if isCloud {
                // Mây không có điểm nhấn trên đầu: phần vòm đã là hình nhận diện.
                EmptyView()
            } else if sky.isDark {
                CompanionCrescentShape()
                    .fill(sky.companionTopAccent)
            } else {
                Circle()
                    .fill(sky.companionTopAccent)
                    .frame(width: 6.8 * sx, height: 6.8 * sy)
                    .position(x: 32 * sx, y: 8.5 * sy)
            }

            // Thân giọt nắng/mây
            bodyShape
                .fill(
                    LinearGradient(
                        colors: isCloud ? [sky.cloudBuddyTop, sky.cloudBuddyBottom] : [sky.companionTop, sky.companionBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay {
                    bodyShape
                        .stroke(sky.companionStroke, lineWidth: max(1, 1.5 * sx))
                }

            // Má hồng hai bên
            Ellipse()
                .fill(sky.companionBlush)
                .frame(width: 6.8 * sx, height: 4.2 * sy)
                .position(x: 18.5 * sx, y: 35.5 * sy)
            Ellipse()
                .fill(sky.companionBlush)
                .frame(width: 6.8 * sx, height: 4.2 * sy)
                .position(x: 45.5 * sx, y: 35.5 * sy)

            // Đôi mắt (có chớp mắt hiếm bằng phaseAnimator khi mở mắt & không Reduce Motion)
            eyesView(sx: sx, sy: sy)

            // Miệng
            mouthView(sx: sx, sy: sy)

            // Hai bàn tay nhỏ bám mép trên thẻ selfie khi đậu
            if isPerched {
                Ellipse()
                    .fill(sky.companionTop)
                    .overlay {
                        Ellipse().stroke(sky.companionStroke, lineWidth: max(0.8, 1.3 * sx))
                    }
                    .frame(width: 12.4 * sx, height: 8.0 * sy)
                    .position(x: 19 * sx, y: 49.5 * sy)

                Ellipse()
                    .fill(sky.companionTop)
                    .overlay {
                        Ellipse().stroke(sky.companionStroke, lineWidth: max(0.8, 1.3 * sx))
                    }
                    .frame(width: 12.4 * sx, height: 8.0 * sy)
                    .position(x: 45 * sx, y: 49.5 * sy)
            }
        }
        .frame(width: width, height: height)
    }

    @ViewBuilder
    private func eyesView(sx: CGFloat, sy: CGFloat) -> some View {
        switch mood {
        case .joy:
            CompanionJoyEyesShape()
                .stroke(sky.companionFeature, style: StrokeStyle(lineWidth: max(1.5, 2.5 * sx), lineCap: .round))

        case .sleeping:
            CompanionSleepingEyesShape()
                .stroke(sky.companionFeature, style: StrokeStyle(lineWidth: max(1.3, 2.2 * sx), lineCap: .round))

        case .waiting, .happy:
            let openEyes = ZStack {
                Circle()
                    .fill(sky.companionFeature)
                    .frame(width: 5.3 * sx, height: 5.3 * sy)
                    .position(x: 24 * sx, y: 30.2 * sy)
                Circle()
                    .fill(sky.companionFeature)
                    .frame(width: 5.3 * sx, height: 5.3 * sy)
                    .position(x: 40 * sx, y: 30.2 * sy)
                Circle()
                    .fill(Sky.companionEyeHighlight)
                    .frame(width: 1.8 * sx, height: 1.8 * sy)
                    .position(x: 24.9 * sx, y: 29.2 * sy)
                Circle()
                    .fill(Sky.companionEyeHighlight)
                    .frame(width: 1.8 * sx, height: 1.8 * sy)
                    .position(x: 40.9 * sx, y: 29.2 * sy)
            }

            blinkingEyes(openEyes)
        }
    }

    @ViewBuilder
    private func blinkingEyes(_ eyes: some View, anchor: UnitPoint = .center) -> some View {
        if shouldBlink {
            eyes.phaseAnimator(BlinkPhase.allCases) { content, phase in
                content.scaleEffect(x: 1, y: phase.eyeScaleY, anchor: anchor)
            } animation: { phase in
                switch phase {
                case .openHold: .easeOut(duration: Motion.companionBlinkOpen)
                case .openPreBlink: .linear(duration: Motion.companionBlinkWait)
                case .closed: .easeIn(duration: Motion.companionBlinkClose)
                }
            }
        } else {
            eyes
        }
    }

    @ViewBuilder
    private func mouthView(sx: CGFloat, sy: CGFloat) -> some View {
        switch mood {
        case .sleeping:
            Circle()
                .fill(sky.companionFeature.opacity(0.72))
                .frame(width: 3.0 * sx, height: 2.2 * sy)
                .position(x: 32 * sx, y: 36.2 * sy)
        case .waiting:
            CompanionSmileShape(isWide: false)
                .stroke(sky.companionFeature, style: StrokeStyle(lineWidth: max(1.3, 2.1 * sx), lineCap: .round))
        case .happy, .joy:
            CompanionSmileShape(isWide: true)
                .stroke(sky.companionFeature, style: StrokeStyle(lineWidth: max(1.4, 2.2 * sx), lineCap: .round))
        }
    }
}

/// Ba tia sao nhỏ bung trên đầu Đốm khi nhảy vui (`Companion Hop`).
private struct CompanionHopSparks: View {
    let trigger: Int

    private struct SparkFrame {
        var progress: Double = 0
        var opacity: Double = 0
    }

    private let targets: [(dx: CGFloat, dy: CGFloat, size: CGFloat)] = [
        (-20, -14, 11),
        (2, -24, 13),
        (22, -12, 10),
    ]

    var body: some View {
        ZStack {
            ForEach(0..<targets.count, id: \.self) { i in
                let t = targets[i]
                CompanionSparkShape()
                    .fill(Sky.companionSpark)
                    .frame(width: t.size, height: t.size)
                    .keyframeAnimator(initialValue: SparkFrame(), trigger: trigger) { content, frame in
                        content
                            .scaleEffect(0.35 + frame.progress * 0.75)
                            .offset(
                                x: t.dx * frame.progress,
                                y: 6 + (t.dy - 6) * frame.progress
                            )
                            .opacity(frame.opacity)
                    } keyframes: { _ in
                        let delay = 0.08 + Double(i) * 0.06
                        KeyframeTrack(\.progress) {
                            LinearKeyframe(0, duration: delay)
                            CubicKeyframe(1, duration: 0.56)
                        }
                        KeyframeTrack(\.opacity) {
                            LinearKeyframe(0, duration: delay)
                            LinearKeyframe(1, duration: 0.18)
                            CubicKeyframe(0, duration: 0.38)
                        }
                    }
            }
        }
    }
}

// MARK: - Pure SwiftUI Shapes (tỉ lệ viewBox 64×60)

private struct CompanionBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 64.0
        let sy = rect.height / 60.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }

        var path = Path()
        path.move(to: p(12, 36))
        path.addCurve(to: p(32, 13), control1: p(12, 22.5), control2: p(21, 13))
        path.addCurve(to: p(52, 36), control1: p(43, 13), control2: p(52, 22.5))
        path.addCurve(to: p(32, 52), control1: p(52, 46.5), control2: p(44.5, 52))
        path.addCurve(to: p(12, 36), control1: p(19.5, 52), control2: p(12, 46.5))
        path.closeSubpath()
        return path
    }
}

/// Thân "Mây": ba vòm tròn trên một đáy bo, cùng khung 64×60 để mắt, má, miệng dùng chung toạ độ với Đốm.
private struct CloudBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 64.0
        let sy = rect.height / 60.0
        func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: rect.minX + (x - r) * sx, y: rect.minY + (y - r) * sy, width: 2 * r * sx, height: 2 * r * sy))
        }
        let base = Path(roundedRect: CGRect(x: rect.minX + 11 * sx, y: rect.minY + 33 * sy, width: 42 * sx, height: 19 * sy), cornerRadius: 9.5 * sy)
        // Hợp nhất để nét viền chỉ chạy quanh mép ngoài, không vẽ đường giao bên trong.
        return base
            .union(circle(21, 34, 10))
            .union(circle(33, 27, 14))
            .union(circle(44, 33, 10))
    }
}

struct CompanionCrownShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 64.0
        let sy = rect.height / 60.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }

        var path = Path()
        path.move(to: p(22.5, 13.5))
        path.addLine(to: p(25.5, 6.5))
        path.addLine(to: p(32, 10.8))
        path.addLine(to: p(38.5, 6.5))
        path.addLine(to: p(41.5, 13.5))
        path.closeSubpath()
        return path
    }
}

private struct CompanionCrescentShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 64.0
        let sy = rect.height / 60.0
        let center = CGPoint(x: rect.minX + 32 * sx, y: rect.minY + 7.2 * sy)
        let r = 4.6 * min(sx, sy)
        var path = Path()
        path.addArc(center: center, radius: r, startAngle: .degrees(-40), endAngle: .degrees(215), clockwise: false)
        path.addArc(
            center: CGPoint(x: center.x + r * 0.42, y: center.y - r * 0.35),
            radius: r * 0.85,
            startAngle: .degrees(190),
            endAngle: .degrees(-25),
            clockwise: true
        )
        path.closeSubpath()
        return path
    }
}

private struct CompanionJoyEyesShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 64.0
        let sy = rect.height / 60.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }

        var path = Path()
        path.move(to: p(21, 31.2))
        path.addQuadCurve(to: p(27, 31.2), control: p(24, 27.6))
        path.move(to: p(37, 31.2))
        path.addQuadCurve(to: p(43, 31.2), control: p(40, 27.6))
        return path
    }
}

private struct CompanionSleepingEyesShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 64.0
        let sy = rect.height / 60.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }

        var path = Path()
        path.move(to: p(21, 30.2))
        path.addQuadCurve(to: p(27, 30.2), control: p(24, 33.4))
        path.move(to: p(37, 30.2))
        path.addQuadCurve(to: p(43, 30.2), control: p(40, 33.4))
        return path
    }
}

private struct CompanionSmileShape: Shape {
    let isWide: Bool

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 64.0
        let sy = rect.height / 60.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }

        var path = Path()
        if isWide {
            path.move(to: p(28.5, 35.5))
            path.addQuadCurve(to: p(35.5, 35.5), control: p(32, 39.2))
        } else {
            path.move(to: p(29.5, 36.2))
            path.addQuadCurve(to: p(34.5, 36.2), control: p(32, 38.4))
        }
        return path
    }
}

private struct CompanionSparkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY
        let rx = rect.width * 0.5
        let ry = rect.height * 0.5
        let inner = min(rx, ry) * 0.28

        var path = Path()
        path.move(to: CGPoint(x: cx, y: cy - ry))
        path.addQuadCurve(to: CGPoint(x: cx + rx, y: cy), control: CGPoint(x: cx + inner, y: cy - inner))
        path.addQuadCurve(to: CGPoint(x: cx, y: cy + ry), control: CGPoint(x: cx + inner, y: cy + inner))
        path.addQuadCurve(to: CGPoint(x: cx - rx, y: cy), control: CGPoint(x: cx - inner, y: cy + inner))
        path.addQuadCurve(to: CGPoint(x: cx, y: cy - ry), control: CGPoint(x: cx - inner, y: cy - inner))
        path.closeSubpath()
        return path
    }
}
