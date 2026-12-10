import SwiftUI

/// Lưới 7 cột (T2…CN) bọc trong thẻ kính nhẹ bo đồng tâm (22pt = 10pt ô + 12pt padding).
struct MonthGrid: View {
    @Environment(\.sky) private var sky
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(Companion.storageKey) private var companion = Companion.dom
    let month: HistoryMonth
    let detailNamespace: Namespace.ID
    let onSelect: (DaySelection) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
    private let headers = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            monthHeader
                .padding(.horizontal, 2)

            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(headers, id: \.self) { label in
                        Text(label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(sky.inkSecondary)
                            .frame(maxWidth: .infinity)
                            .accessibilityHidden(true)
                    }
                }

                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(0..<month.leadingBlanks, id: \.self) { _ in
                        Color.clear
                            .aspectRatio(3 / 4, contentMode: .fit)
                            .accessibilityHidden(true)
                    }
                    ForEach(month.days) { day in
                        DayCell(day: day, detailNamespace: detailNamespace, onSelect: onSelect)
                    }
                }
                .overlay(alignment: .topLeading) {
                    if month.showsFullMonthStamp && !typeSize.isAccessibilitySize {
                        fullMonthStampOverlay
                    }
                }
            }
            // Ô 3:4 rộng ~45pt: chữ to hơn mức này sẽ đè lên ảnh. VoiceOver đọc nhãn đầy đủ.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .padding(.top, 14)
        .padding(.horizontal, Metrics.monthCardPadding)
        .padding(.bottom, Metrics.monthCardPadding)
        .softGlassCard(cornerRadius: Metrics.monthCardCorner, sky: sky)
    }

    private var fullMonthStampOverlay: some View {
        GeometryReader { geo in
            let colSpacing: CGFloat = 6
            let cellWidth = max(0, (geo.size.width - colSpacing * 6) / 7)
            let cellHeight = cellWidth * (4.0 / 3.0)
            let blanks = CGFloat(month.leadingBlanks)
            let stampWidth = blanks * cellWidth + max(0, blanks - 1) * colSpacing

            HStack(spacing: 9) {
                if companion.isVisible {
                    CompanionView(sky: sky, mood: .joy, size: 34, hasCrown: true)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("Trọn tháng \(month.month)")
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .foregroundStyle(sky.ink)
                        .lineLimit(1)
                    Text("Đủ \(month.presentDays)/\(month.requiredDays) ngày làm")
                        .font(.caption2.weight(.medium).monospacedDigit())
                        .foregroundStyle(sky.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(width: stampWidth, height: max(44, cellHeight - 6), alignment: .leading)
            .background(sky.surface, in: .rect(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(sky.softCardBorder, lineWidth: 1)
            }
            .frame(width: stampWidth, height: cellHeight, alignment: .center)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Trọn tháng \(month.month), đủ \(month.presentDays) trên \(month.requiredDays) ngày làm")
        }
        .allowsHitTesting(false)
    }

    private var monthHeader: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))

        return layout {
            Text(month.title)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(sky.ink)
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 4)
            }
            monthProgress
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(month.title), có mặt \(month.presentDays) trên \(month.requiredDays) ngày")
        .accessibilityAddTraits(.isHeader)
    }

    private var monthProgress: some View {
        HStack(spacing: 8) {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(sky.track)
                Capsule()
                    .fill(sky.accent)
                    .frame(width: 42 * month.attendanceRatio)
            }
            .frame(width: 42, height: 5)
            .clipped()
            .accessibilityHidden(true)

            Text("\(month.presentDays)/\(month.requiredDays) ngày")
                .font(.caption.weight(.medium).monospacedDigit())
                .foregroundStyle(sky.inkSecondary)
                .fixedSize(horizontal: true, vertical: false)
        }
    }
}

/// Một ô ngày trong lưới tháng.
struct DayCell: View {
    @Environment(AttendanceStore.self) private var store
    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.todayStart) private var todayStart

    let day: HistoryDay
    let detailNamespace: Namespace.ID
    let onSelect: (DaySelection) -> Void

    private var todayKey: DayKey { store.calendar.dayKey(for: todayStart) }

    var body: some View {
        if case let .photo(checkIn) = day.kind {
            Button {
                onSelect(DaySelection(dayKey: day.key))
            } label: {
                photoCell(checkIn: checkIn)
            }
            .buttonStyle(PressScaleButtonStyle())
            .matchedTransitionSource(id: day.key, in: detailNamespace)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityHint("Chạm để xem lớn")
        } else {
            Color.clear
                .aspectRatio(3 / 4, contentMode: .fit)
                .overlay { nonPhotoContent }
                .overlay(alignment: .topLeading) { number(inset: 5) }
                .clipShape(.rect(cornerRadius: Metrics.cellCorner))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityLabel)
        }
    }

    private var hasVideo: Bool {
        store.hasVideo(for: day.key)
    }

    private func photoCell(checkIn: CheckIn) -> some View {
        let showsVideoBadge = hasVideo
        return Color.clear
            .aspectRatio(3 / 4, contentMode: .fit)
            .overlay {
                if checkIn.checkOut?.photoFile != nil {
                    // Thẻ xếp chồng gọn trong ô: ảnh vào co 3pt mỗi cạnh, tấm ra scale 0.9, xoay 6°, offset (2,-2).
                    ZStack {
                        Color.clear
                            .overlay {
                                SelfieImage(dayKey: day.key, kind: .checkOut, checkIn: checkIn, size: .cell) {
                                    MissingPhoto()
                                }
                            }
                            .clipped()
                            .clipShape(.rect(cornerRadius: Metrics.cellCorner - 2))
                            .scaleEffect(Metrics.stackCellBackScale)
                            .rotationEffect(.degrees(reduceMotion ? 0 : Metrics.stackCellBackRotation))
                            .offset(Metrics.stackCellBackOffset)
                            .shadow(color: Sky.shadow.opacity(0.22), radius: 2, y: 1)

                        Color.clear
                            .overlay {
                                SelfieImage(dayKey: day.key, kind: .checkIn, checkIn: checkIn, size: .cell) {
                                    MissingPhoto()
                                }
                            }
                            .clipped()
                            .overlay(
                                LinearGradient(
                                    colors: [Sky.photoScrim.opacity(0.55), .clear],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                            .overlay(alignment: .topLeading) {
                                number(inset: 4)
                            }
                            .overlay(alignment: .bottomTrailing) {
                                if showsVideoBadge {
                                    VideoBadge(style: .cell)
                                        .padding(4)
                                }
                            }
                            .clipShape(.rect(cornerRadius: Metrics.cellCorner - 2))
                            .shadow(color: Sky.shadow.opacity(0.24), radius: 2, y: 1)
                            .padding(Metrics.stackCellInset)
                    }
                    .compositingGroup()
                } else {
                    Color.clear
                        .overlay {
                            SelfieImage(dayKey: day.key, kind: .checkIn, checkIn: checkIn, size: .cell) {
                                MissingPhoto()
                            }
                        }
                        .clipped()
                        .overlay(
                            LinearGradient(
                                colors: [Sky.photoScrim.opacity(0.55), .clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .overlay(alignment: .topLeading) {
                            number(inset: 5)
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if showsVideoBadge {
                                VideoBadge(style: .cell)
                                    .padding(4)
                            }
                        }
                        .overlay(alignment: .bottomLeading) {
                            if day.key < todayKey {
                                Image(systemName: "circle.lefthalf.filled")
                                    .font(.system(size: 9))
                                    .foregroundStyle(Sky.onPhoto.opacity(0.92))
                                    .frame(width: 16, height: 16)
                                    .background(Sky.photoScrim.opacity(0.55), in: .circle)
                                    .padding(4)
                                    .accessibilityHidden(true)
                            }
                        }
                        .clipShape(.rect(cornerRadius: Metrics.cellCorner))
                }
            }
    }

    @ViewBuilder
    private var nonPhotoContent: some View {
        switch day.kind {
        case .photo:
            EmptyView()
        case .off:
            // P2-21: bỏ opacity 0.55, dùng inkSecondary để đảm bảo tương phản ≥ 3:1.
            Image(systemName: "moon.zzz.fill")
                .font(.footnote)
                .foregroundStyle(sky.inkSecondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(sky.surface)
        case .today:
            RoundedRectangle(cornerRadius: Metrics.cellCorner)
                .strokeBorder(sky.accent, style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
        case .missed:
            RoundedRectangle(cornerRadius: Metrics.cellCorner)
                .strokeBorder(sky.ink.opacity(0.2), lineWidth: 1)
        case .nonWork, .future:
            EmptyView()
        }
    }

    private func number(inset: CGFloat) -> some View {
        Text("\(day.day)")
            // Ngày không phải làm/tương lai: chữ mảnh thay vì nhạt, để vẫn đủ tương phản.
            .font(.caption2.weight(isQuiet ? .regular : .bold).monospacedDigit())
            .foregroundStyle(isPhoto ? Sky.onPhoto : sky.inkSecondary)
            .padding(inset)
    }

    private var isPhoto: Bool {
        if case .photo = day.kind { true } else { false }
    }

    private var isQuiet: Bool {
        switch day.kind {
        case .future, .nonWork: true
        default: false
        }
    }

    private var dayName: String {
        store.calendar.date(for: day.key).map { DayText.long($0, calendar: store.calendar) } ?? "Ngày \(day.day)"
    }

    private var accessibilityLabel: String {
        switch day.kind {
        case let .photo(checkIn):
            let inClock = DayText.clock(checkIn.time, calendar: store.calendar)
            let videoSuffix = hasVideo ? ", video" : ""
            if let checkOut = checkIn.checkOut, checkOut.photoFile != nil {
                let outClock = DayText.clock(checkOut.time, calendar: store.calendar)
                return "\(dayName), vào \(inClock), ra \(outClock), 2 ảnh\(videoSuffix)"
            }
            let status = day.key < todayKey ? ", chưa chụp ra về" : day.key == todayKey ? ", đang làm" : ""
            return "\(dayName), vào \(inClock)\(status)\(videoSuffix)"
        case .off:
            return "\(dayName), nghỉ"
        case .missed:
            return "\(dayName), vắng"
        case .today:
            return "Hôm nay, chưa có mặt"
        case .nonWork:
            return "\(dayName), không phải ngày làm"
        case .future:
            return dayName
        }
    }
}
