import SwiftUI

/// Cuộn phim ngang: các ngày gần nhất ← thẻ hôm nay (canh giữa khi mở) → ngày phải làm kế tiếp.
struct FilmStrip: View {
    @Environment(AttendanceStore.self) private var store

    let items: [FilmItem]
    let todayKey: DayKey
    let todayCheckIn: CheckIn?
    let todayState: TodayState
    let holdProgress: CGFloat
    let holdBorderOpacity: Double
    let holdBorderLineWidth: CGFloat
    let isHolding: Bool
    let offBounceTrigger: Int
    let checkOutPhotoOnTop: Bool
    let checkOutInFrontZIndex: Bool
    let checkOutDealTrigger: Int
    var celebrationTrigger: Int = 0
    var isCelebratingCapture: Bool = false
    let detailNamespace: Namespace.ID
    let cameraNamespace: Namespace.ID
    let onPressing: (Bool) -> Void
    let onComplete: () -> Void
    let onSelectPhoto: (DaySelection) -> Void

    @State private var position: String?

    var body: some View {
        GeometryReader { geo in
            ScrollView(.horizontal) {
                HStack(spacing: Metrics.cardSpacing) {
                    ForEach(items) { item in
                        card(for: item)
                            .frame(width: Metrics.cardSize.width, height: Metrics.cardSize.height)
                            .modifier(CarouselDepth())
                            .id(item.id)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, max(0, (geo.size.width - Metrics.cardSize.width) / 2), for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $position, anchor: .center)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onAppear {
                if position == nil {
                    position = FilmItem.todayID
                }
            }
        }
        .frame(height: Metrics.cardSize.height)
    }

    @ViewBuilder
    private func card(for item: FilmItem) -> some View {
        switch item {
        case let .photo(key, checkIn, label):
            // P2-19 / M10: nút nhấn có PressScaleButtonStyle; M5: zoom transition nguồn cả xấp.
            Button {
                onSelectPhoto(DaySelection(dayKey: key))
            } label: {
                PhotoCard(dayKey: key, checkIn: checkIn, label: label)
            }
            .buttonStyle(PressScaleButtonStyle())
            .matchedTransitionSource(id: key, in: detailNamespace)
            .accessibilityHint("Chạm để xem lớn")
        case let .off(_, label):
            OffCard(label: label)
        case let .missed(_, label):
            MissedCard(label: label)
        case .today:
            todayCard
        case let .next(_, label):
            NextDayCard(label: label)
        }
    }

    @ViewBuilder
    private var todayCard: some View {
        let base = TodayCard(
            dayKey: todayKey,
            checkIn: todayCheckIn,
            state: todayState,
            progress: holdProgress,
            borderOpacity: holdBorderOpacity,
            borderLineWidth: holdBorderLineWidth,
            isHolding: isHolding,
            offBounceTrigger: offBounceTrigger,
            checkOutPhotoOnTop: checkOutPhotoOnTop,
            checkOutInFrontZIndex: checkOutInFrontZIndex,
            checkOutDealTrigger: checkOutDealTrigger,
            celebrationTrigger: celebrationTrigger,
            isCelebratingCapture: isCelebratingCapture
        )

        switch todayState.kind {
        case .checkedOut:
            // Đã ra về: chạm = xem lớn, giữ không làm gì (chụp lại nằm trong xem lớn).
            Button {
                onSelectPhoto(DaySelection(dayKey: todayKey))
            } label: {
                base
            }
            .buttonStyle(PressScaleButtonStyle())
            .matchedTransitionSource(id: todayKey, in: detailNamespace)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(todayAccessibilityLabel)
            .accessibilityHint("Chạm để xem lớn")
            .accessibilityInputLabels(["Hôm nay", "Xem lớn"])

        case .checkedIn:
            // Đã vào, chưa ra: chạm = xem lớn (P1-4), giữ 1s = ra về (mục 10).
            base
                .matchedTransitionSource(id: todayKey, in: detailNamespace)
                .matchedTransitionSource(id: FilmItem.todayID, in: cameraNamespace)
                .onTapGesture {
                    onSelectPhoto(DaySelection(dayKey: todayKey))
                }
                .onLongPressGesture(
                    minimumDuration: 1,
                    maximumDistance: 40,
                    perform: onComplete,
                    onPressingChanged: onPressing
                )
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(todayAccessibilityLabel)
                .accessibilityHint(todayAccessibilityHint)
                .accessibilityAction {
                    onSelectPhoto(DaySelection(dayKey: todayKey))
                }
                .accessibilityAction(named: "Ra về", onComplete)
                .accessibilityInputLabels(["Ra về", "Xem lớn"])

        case .beforeStart, .late, .notWorkDay, .firstDay:
            base
                .matchedTransitionSource(id: FilmItem.todayID, in: cameraNamespace) { source in
                    source.clipShape(.rect(cornerRadius: Metrics.cardCorner))
                }
                .onLongPressGesture(
                    minimumDuration: 1,
                    maximumDistance: 40,
                    perform: onComplete,
                    onPressingChanged: onPressing
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(todayAccessibilityLabel)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Mở camera để chụp ảnh có mặt")
                .accessibilityAction(.default, onComplete)
                .accessibilityAction(named: "Có mặt", onComplete)
                .accessibilityInputLabels(["Có mặt", "Chấm công"])

        case .off:
            base
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Hôm nay nghỉ")
        }
    }

    private var todayAccessibilityLabel: String {
        let kind = checkOutPhotoOnTop ? .checkOut : todayCheckIn?.coverKind ?? .checkIn
        let mediaSuffix = (store.hasVideo(for: todayKey) ? ", video" : "")
            + (todayCheckIn?.cameraAccessibilitySuffix(for: kind) ?? "")
        switch todayState.kind {
        case .checkedOut:
            if let checkIn = todayCheckIn, let checkOut = checkIn.checkOut {
                let outClock = DayText.clock(checkOut.time, calendar: store.calendar)
                guard let arrival = checkIn.arrivalTime else {
                    return "Hôm nay, \(HalfDayStatus.missingIn.label), ra \(outClock)\(mediaSuffix)"
                }
                let inClock = DayText.clock(arrival, calendar: store.calendar)
                let photoSuffix = checkOut.photoFile != nil ? ", 2 ảnh" : ""
                return "Hôm nay, vào \(inClock), ra \(outClock)\(photoSuffix)\(mediaSuffix)"
            }
            return "Hôm nay, đã ra về\(mediaSuffix)"
        case .checkedIn:
            if let arrival = todayCheckIn?.arrivalTime {
                return "Hôm nay, đã có mặt lúc \(DayText.clock(arrival, calendar: store.calendar))\(mediaSuffix)"
            }
            return "Hôm nay, đã có mặt\(mediaSuffix)"
        case .notWorkDay:
            return "Hôm nay được nghỉ, giữ để có mặt tăng ca"
        default:
            return "Hôm nay, chưa có mặt"
        }
    }

    private var todayAccessibilityHint: String {
        todayState.isNearWorkEnd
            ? "Chạm để xem lớn, giữ 1 giây để ra về"
            : "Chạm để xem lớn"
    }
}

/// Thẻ hai bên nhỏ lại, nghiêng nhẹ và mờ đi; Reduce Motion chỉ giữ mờ.
private struct CarouselDepth: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let reduced = reduceMotion
        content.scrollTransition(.interactive, axis: .horizontal) { view, phase in
            view
                .scaleEffect(reduced ? 1 : 1 - abs(phase.value) * 0.16)
                .rotation3DEffect(.degrees(reduced ? 0 : phase.value * -14), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                .opacity(1 - abs(phase.value) * 0.35)
        }
    }
}
