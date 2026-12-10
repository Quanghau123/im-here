import Foundation

/// Câu chữ ngày giờ tiếng Việt, tự định dạng để không phụ thuộc locale máy.
enum DayText {
    /// "8:12", "23:05".
    static func clock(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return clock(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
    }

    static func clock(hour: Int, minute: Int) -> String {
        "\(hour):" + (minute < 10 ? "0\(minute)" : "\(minute)")
    }

    /// `Calendar` weekday 1 = CN … 7 = T7 → "Chủ Nhật", "Thứ Hai" …
    static func weekdayName(_ weekday: Int) -> String {
        switch weekday {
        case 1: "Chủ Nhật"
        case 2: "Thứ Hai"
        case 3: "Thứ Ba"
        case 4: "Thứ Tư"
        case 5: "Thứ Năm"
        case 6: "Thứ Sáu"
        default: "Thứ Bảy"
        }
    }

    /// "THỨ TƯ, 9 THÁNG 12".
    static func header(_ date: Date, calendar: Calendar) -> String {
        long(date, calendar: calendar).uppercased(with: Locale(identifier: "vi_VN"))
    }

    /// "Thứ Tư, 9 tháng 12".
    static func long(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.weekday, .day, .month], from: date)
        return "\(weekdayName(parts.weekday ?? 1)), \(parts.day ?? 0) tháng \(parts.month ?? 0)"
    }

    /// "Thứ Ba 1/12" — nhãn thẻ trong cuộn phim.
    static func short(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.weekday, .day, .month], from: date)
        return "\(weekdayName(parts.weekday ?? 1)) \(parts.day ?? 0)/\(parts.month ?? 0)"
    }

    /// "48 phút", "2 giờ", "2 giờ 5 phút". Âm được lấy trị tuyệt đối.
    static func duration(minutes: Int) -> String {
        let total = abs(minutes)
        let hours = total / 60
        let rest = total % 60
        if hours == 0 { return "\(rest) phút" }
        return rest == 0 ? "\(hours) giờ" : "\(hours) giờ \(rest) phút"
    }

    /// "41g 33p", "2g", "16p". Âm được lấy trị tuyệt đối.
    static func shortDuration(minutes: Int) -> String {
        let total = abs(minutes)
        let hours = total / 60
        let rest = total % 60
        if hours == 0 { return "\(rest)p" }
        return rest == 0 ? "\(hours)g" : "\(hours)g \(rest)p"
    }

    /// "Tháng 12" nếu cùng năm hiện tại, ngược lại "Tháng 12, 2025".
    static func monthTitle(year: Int, month: Int, currentYear: Int) -> String {
        year == currentYear ? "Tháng \(month)" : "Tháng \(month), \(year)"
    }
}
