import SwiftUI

/// Lưới 7 cột (T2…CN) cho một tháng trong màn Lịch sử.
struct MonthGrid: View {
    @Environment(\.sky) private var sky
    let month: HistoryMonth
    let detailNamespace: Namespace.ID
    let onSelect: (DaySelection) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
    private let headers = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(month.title)
                .font(.system(.title2, design: .rounded, weight: .semibold))
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(headers, id: \.self) { label in
                    Text(label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(sky.inkSecondary)
                        .accessibilityHidden(true)
                }
                ForEach(0..<month.leadingBlanks, id: \.self) { _ in
                    Color.clear
                        .aspectRatio(3 / 4, contentMode: .fit)
                        .accessibilityHidden(true)
                }
                ForEach(month.days) { day in
                    DayCell(day: day, detailNamespace: detailNamespace, onSelect: onSelect)
                }
            }
            // Ô 3:4 rộng ~45pt: chữ to hơn mức này sẽ đè lên ảnh. VoiceOver đọc nhãn đầy đủ.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
    }
}

/// Một ô ngày trong lưới tháng.
struct DayCell: View {
    @Environment(AttendanceStore.self) private var store
    @Environment(\.sky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let day: HistoryDay
    let detailNamespace: Namespace.ID
    let onSelect: (DaySelection) -> Void

    private var isStackedPhoto: Bool {
        if case let .photo(checkIn) = day.kind {
            return checkIn.checkOut?.photoFile != nil
        }
        return false
    }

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

    private func photoCell(checkIn: CheckIn) -> some View {
        Color.clear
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
            if let checkOut = checkIn.checkOut {
                let outClock = DayText.clock(checkOut.time, calendar: store.calendar)
                let photoSuffix = checkOut.photoFile != nil ? ", 2 ảnh" : ""
                return "\(dayName), vào \(inClock), ra \(outClock)\(photoSuffix)"
            }
            return "\(dayName), vào \(inClock)"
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
