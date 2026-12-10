import SwiftUI

/// Dấu nửa ngày trên ảnh. Nhãn VoiceOver nằm ở thẻ cha.
struct HalfDayBadge: View {
    enum Style {
        case cell
        case card
    }

    let status: HalfDayStatus
    let style: Style

    var body: some View {
        let diameter: CGFloat = style == .cell ? 16 : 26
        Image(systemName: status.symbolName)
            .font(.system(size: style == .cell ? 9 : 13, weight: .medium))
            .foregroundStyle(Sky.onPhoto)
            .frame(width: diameter, height: diameter)
            .background(Sky.photoScrim.opacity(0.6), in: .circle)
            .accessibilityHidden(true)
    }
}

extension HalfDayStatus {
    var symbolName: String {
        switch self {
        case .missingOut: "circle.lefthalf.filled"
        case .missingIn: "circle.righthalf.filled"
        }
    }

    var label: String {
        switch self {
        case .missingOut: "chưa chụp ra về"
        case .missingIn: "thiếu giờ vào"
        }
    }
}

extension CheckIn {
    func photoAccessibilityDetails(calendar: Calendar, dayKey: DayKey, todayKey: DayKey) -> String {
        if halfDayStatus == .missingIn, let checkOut {
            let outClock = DayText.clock(checkOut.time, calendar: calendar)
            return "nửa ngày, \(HalfDayStatus.missingIn.label), ra \(outClock)"
        }
        let inClock = arrivalTime.map { DayText.clock($0, calendar: calendar) } ?? "—"
        if let checkOut, checkOut.photoFile != nil {
            let outClock = DayText.clock(checkOut.time, calendar: calendar)
            return "vào \(inClock), ra \(outClock), 2 ảnh"
        }
        if dayKey < todayKey {
            return "nửa ngày, vào \(inClock), \(HalfDayStatus.missingOut.label)"
        }
        return dayKey == todayKey ? "vào \(inClock), đang làm" : "vào \(inClock)"
    }
}
