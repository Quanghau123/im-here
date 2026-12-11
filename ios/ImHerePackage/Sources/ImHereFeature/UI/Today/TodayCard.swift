import SwiftUI

/// Bốn góc khung ngắm camera.
struct Viewfinder: Shape {
    var hiddenCorner: PiPCorner?

    func path(in rect: CGRect) -> Path {
        let length: CGFloat = 22
        var path = Path()
        let corners: [(CGPoint, CGFloat, CGFloat)] = [
            (CGPoint(x: rect.minX, y: rect.minY), 1, 1),
            (CGPoint(x: rect.maxX, y: rect.minY), -1, 1),
            (CGPoint(x: rect.minX, y: rect.maxY), 1, -1),
            (CGPoint(x: rect.maxX, y: rect.maxY), -1, -1),
        ]
        for (index, (corner, dx, dy)) in corners.enumerated() {
            guard PiPCorner.allCases[index] != hiddenCorner else { continue }
            path.move(to: CGPoint(x: corner.x, y: corner.y + dy * length))
            path.addLine(to: corner)
            path.addLine(to: CGPoint(x: corner.x + dx * length, y: corner.y))
        }
        return path
    }
}

/// Thẻ ngày nghỉ: kính mờ + icon ngủ + nhãn ngày (M13: symbolEffect bounce).
struct OffCard: View {
    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let label: String
    var bounceTrigger: Int = 0

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "moon.zzz.fill")
                .font(.largeTitle)
                .symbolEffect(.bounce, value: reduceMotion ? 0 : bounceTrigger)
            Text("Nghỉ")
                .font(.title2.weight(.semibold))
            Text(label)
                .font(.footnote.weight(.semibold))
        }
        .foregroundStyle(sky.inkSecondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassCard(cornerRadius: Metrics.cardCorner)
        .accessibilityElement(children: .combine)
    }
}

/// Thẻ ngày vắng trong cuộn phim: viền ink 20%, chữ "Vắng", không màu cảnh báo.
struct MissedCard: View {
    @Environment(\.sky) private var sky
    let label: String

    var body: some View {
        VStack(spacing: 6) {
            Text("Vắng")
                .font(.title3.weight(.semibold))
            Text(label)
                .font(.footnote.weight(.semibold))
        }
        .foregroundStyle(sky.inkSecondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            RoundedRectangle(cornerRadius: Metrics.cardCorner)
                .strokeBorder(sky.ink.opacity(0.2), lineWidth: 1.5)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Thẻ ngày phải làm kế tiếp ("Mai" hoặc tên thứ), viền nét đứt, ẩn với VoiceOver.
struct NextDayCard: View {
    @Environment(\.sky) private var sky
    let label: String

    var body: some View {
        Text(label)
            .font(.title3.weight(.semibold))
            .foregroundStyle(sky.ink.opacity(0.4))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.cardCorner)
                    .strokeBorder(sky.ink.opacity(0.18), style: StrokeStyle(lineWidth: 2, dash: [6, 8]))
            }
            .accessibilityHidden(true)
    }
}

/// Các giá trị keyframe của hiệu ứng "chia bài" khi chụp ảnh ra về xong.
private struct CheckOutDealValues {
    var offsetX: CGFloat = Metrics.stackCardOffset.width
    var offsetY: CGFloat = Metrics.stackCardOffset.height
    var rotation: Double = Metrics.stackCardRotation
    var scale: CGFloat = Metrics.stackCardScale
}

/// Thẻ hôm nay: khung ngắm (P1-5, P2-22), thẻ nghỉ (M13), hoặc ảnh selfie / xấp 2 ảnh ra về + viền giữ (M1, P1-1).
struct TodayCard: View {
    @Environment(AttendanceStore.self) private var store
    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let dayKey: DayKey
    let checkIn: CheckIn?
    let state: TodayState
    let progress: CGFloat
    let borderOpacity: Double
    let borderLineWidth: CGFloat
    let isHolding: Bool
    let offBounceTrigger: Int
    let checkOutPhotoOnTop: Bool
    let checkOutInFrontZIndex: Bool
    let checkOutDealTrigger: Int
    var celebrationTrigger: Int = 0
    var isCelebratingCapture: Bool = false

    @AppStorage(Companion.storageKey) private var companion = Companion.dom

    private var showsPerchedCompanion: Bool {
        companion.isVisible && (state.kind == .checkedIn || state.kind == .checkedOut) && checkIn != nil
    }

    var body: some View {
        ZStack {
            if (state.kind == .checkedIn || state.kind == .checkedOut), let checkIn {
                todayPhotoStack(checkIn: checkIn)
                    .transition(Motion.revealTransition(reduceMotion: reduceMotion))
            } else if state.kind == .off {
                OffCard(label: "Hôm nay", bounceTrigger: offBounceTrigger)
                    .transition(Motion.stateTransition(reduceMotion: reduceMotion))
            } else {
                viewfinderCard
                    .transition(Motion.stateTransition(reduceMotion: reduceMotion))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            RoundedRectangle(cornerRadius: Metrics.cardCorner)
                .trim(from: 0, to: progress)
                .stroke(sky.accent, style: StrokeStyle(lineWidth: borderLineWidth, lineCap: .round))
                .opacity(progress > 0 ? borderOpacity : 0)
        }
        .overlay {
            SunburstRingOverlay(trigger: celebrationTrigger)
        }
        .overlay(alignment: .topTrailing) {
            if showsPerchedCompanion {
                // Đốm đậu trên mép trên thẻ selfie (nằm ngoài vùng ảnh, không che mặt).
                CompanionView(
                    sky: sky,
                    mood: isCelebratingCapture ? .joy : .happy,
                    size: 52,
                    isPerched: true,
                    hopTrigger: celebrationTrigger
                )
                .shadow(color: Sky.shadow.opacity(0.16), radius: 6, y: 4)
                .offset(x: -18, y: -35)
                .transition(.opacity)
            }
        }
        .scaleEffect(isHolding && !reduceMotion ? 0.96 : 1)
        .animation(isHolding ? Motion.press : Motion.holdPop, value: isHolding)
    }

    @ViewBuilder
    private func todayPhotoStack(checkIn: CheckIn) -> some View {
        ZStack {
            if checkIn.halfDayStatus == nil {
                if reduceMotion {
                    checkOutLayer(checkIn: checkIn)
                        .offset(Metrics.stackCardReducedOffset)
                    if checkOutPhotoOnTop {
                        checkOutLayer(checkIn: checkIn)
                            .transition(.opacity)
                            .zIndex(2)
                    }
                } else {
                    checkOutLayer(checkIn: checkIn)
                        .zIndex(checkOutInFrontZIndex ? 2 : 0)
                }
            }
            checkInLayer(checkIn: checkIn)
                .zIndex(1)
        }
    }

    private func checkInLayer(checkIn: CheckIn) -> some View {
        let kind = checkIn.coverKind
        return Color.clear
            .overlay {
                SelfieImage(dayKey: dayKey, kind: kind, checkIn: checkIn, size: .card) { MissingPhoto() }
            }
            .clipped()
            .savedPhotoPiP(store: store, dayKey: dayKey, kind: kind, checkIn: checkIn, style: .card)
            .overlay(alignment: .topTrailing) {
                if checkIn.isBackCameraOnly { BackCameraBadge().padding(14) }
            }
            .overlay(alignment: .topLeading) {
                if store.hasVideo(for: dayKey) {
                    VideoBadge(style: .card)
                        .padding(.leading, 14)
                        .padding(.top, checkIn.corner(for: kind) == .topLeading
                            && store.secondaryPhotoURL(for: dayKey, kind: kind) != nil ? 112 : 14)
                }
            }
            .overlay(alignment: .bottom) {
                todayCardLabel(checkIn: checkIn)
            }
            .clipShape(.rect(cornerRadius: Metrics.cardCorner))
            .shadow(color: Sky.shadow.opacity(0.18), radius: 18, y: 10)
    }

    @ViewBuilder
    private func checkOutLayer(checkIn: CheckIn) -> some View {
        let card = Color.clear
            .overlay {
                SelfieImage(dayKey: dayKey, kind: .checkOut, checkIn: checkIn, size: .card) { MissingPhoto() }
            }
            .clipped()
            .savedPhotoPiP(store: store, dayKey: dayKey, kind: .checkOut, checkIn: checkIn, style: .card)
            .overlay(alignment: .topTrailing) {
                if checkIn.isBackCameraOnly { BackCameraBadge().padding(14) }
            }
            .clipShape(.rect(cornerRadius: Metrics.cardCorner))
            .shadow(color: Sky.shadow.opacity(0.18), radius: 18, y: 10)
            .transition(Motion.revealTransition(reduceMotion: reduceMotion))

        if reduceMotion {
            card
        } else {
            card
                .keyframeAnimator(
                    initialValue: CheckOutDealValues(),
                    trigger: checkOutDealTrigger
                ) { content, values in
                    let x = checkOutPhotoOnTop ? 0 : values.offsetX
                    let y = checkOutPhotoOnTop ? 0 : values.offsetY
                    let rot = checkOutPhotoOnTop ? 0 : values.rotation
                    let sc = checkOutPhotoOnTop ? 1 : values.scale
                    content
                        .scaleEffect(sc)
                        .rotationEffect(.degrees(rot))
                        .offset(x: x, y: y)
                } keyframes: { _ in
                    KeyframeTrack(\.offsetX) {
                        MoveKeyframe(0)
                        CubicKeyframe(150, duration: Motion.checkOutDealOutDuration)
                        SpringKeyframe(
                            Metrics.stackCardOffset.width,
                            duration: Motion.checkOutDealBackDuration,
                            spring: .init(duration: Motion.checkOutDealBackDuration, bounce: Motion.checkOutDealBackBounce)
                        )
                    }
                    KeyframeTrack(\.offsetY) {
                        MoveKeyframe(0)
                        CubicKeyframe(-3, duration: Motion.checkOutDealOutDuration)
                        SpringKeyframe(
                            Metrics.stackCardOffset.height,
                            duration: Motion.checkOutDealBackDuration,
                            spring: .init(duration: Motion.checkOutDealBackDuration, bounce: Motion.checkOutDealBackBounce)
                        )
                    }
                    KeyframeTrack(\.rotation) {
                        MoveKeyframe(0)
                        CubicKeyframe(4, duration: Motion.checkOutDealOutDuration)
                        SpringKeyframe(
                            Metrics.stackCardRotation,
                            duration: Motion.checkOutDealBackDuration,
                            spring: .init(duration: Motion.checkOutDealBackDuration, bounce: Motion.checkOutDealBackBounce)
                        )
                    }
                    KeyframeTrack(\.scale) {
                        MoveKeyframe(1)
                        CubicKeyframe(0.97, duration: Motion.checkOutDealOutDuration)
                        SpringKeyframe(
                            Metrics.stackCardScale,
                            duration: Motion.checkOutDealBackDuration,
                            spring: .init(duration: Motion.checkOutDealBackDuration, bounce: Motion.checkOutDealBackBounce)
                        )
                    }
                }
        }
    }

    @ViewBuilder
    private func todayCardLabel(checkIn: CheckIn) -> some View {
        if state.kind == .checkedIn {
            // Gần giờ tan (giờ tan − 60′): hiện kính mờ "Giữ để ra về"; trước đó hiện "Hôm nay" + "Giữ để ra về khi tan làm".
            if state.isNearWorkEnd {
                Text("Giữ để ra về")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Sky.onPhoto)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Sky.photoScrim.opacity(0.45), in: .capsule)
                    .glassCard(cornerRadius: 18)
                    .padding(.bottom, 14)
                    .frame(maxWidth: .infinity)
                    .background(
                        LinearGradient(colors: [.clear, Sky.photoScrim.opacity(0.35)], startPoint: .top, endPoint: .bottom)
                    )
                    .transition(.opacity)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hôm nay")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    Text("Giữ để ra về khi tan làm")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Sky.onPhoto.opacity(0.88))
                }
                .foregroundStyle(Sky.onPhoto)
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    Sky.bottomTextScrim
                )
            }
        } else if let checkOut = checkIn.checkOut {
            // Đã ra: giờ lớn hiện tổng giờ làm (9:33), trên thẻ hiện "8:12 → 17:45" + "Hôm nay · 2 ảnh".
            let inClock = checkIn.arrivalTime.map { DayText.clock($0, calendar: store.calendar) } ?? "—"
            let outClock = DayText.clock(checkOut.time, calendar: store.calendar)
            let subtitle = checkIn.halfDayStatus == nil ? "Hôm nay · 2 ảnh" : "Hôm nay"
            VStack(alignment: .leading, spacing: 2) {
                Text("\(inClock) → \(outClock)")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(subtitle)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Sky.onPhoto.opacity(0.88))
            }
            .foregroundStyle(Sky.onPhoto)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Sky.bottomTextScrim
            )
        }
    }

    private var viewfinderCard: some View {
        let isNonWorkDay = state.kind == .notWorkDay
        let cornerColor = isNonWorkDay ? sky.ink.opacity(0.35) : Sky.viewfinderInk.opacity(0.35)
        let textColor = isNonWorkDay ? sky.ink : Sky.viewfinderInk
        let prompt = isNonWorkDay ? "Giữ nếu hôm nay có làm" : "Giữ để có mặt"

        return ZStack {
            if isNonWorkDay {
                // P1-5: ngày không phải làm dùng nền kính 100% độ đậm, không làm mờ 50%.
                Color.clear.glassCard(cornerRadius: Metrics.cardCorner)
            } else if sky.isDark {
                sky.viewfinderGlass
                RoundedRectangle(cornerRadius: Metrics.cardCorner)
                    .strokeBorder(sky.viewfinderBorder, lineWidth: 1)
            } else {
                RadialGradient(
                    colors: [sky.viewfinderTop, sky.viewfinderBottom],
                    center: .top,
                    startRadius: 10,
                    endRadius: 360
                )
            }
            Viewfinder()
                .stroke(cornerColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .padding(22)
            // P2-22: bỏ camera.fill, bốn góc khung đã đủ gợi ý camera.
            Text(prompt)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(textColor)
                .padding(.horizontal, 20)
        }
        .clipShape(.rect(cornerRadius: Metrics.cardCorner))
        .shadow(color: Sky.shadow.opacity(isNonWorkDay ? 0.14 : 0.25), radius: 24, y: 14)
    }
}
