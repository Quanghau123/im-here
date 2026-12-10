import Foundation

enum SettingsText {
    static func reminderSummary(for data: AttendanceData) -> (display: String, spoken: String) {
        guard data.remindersOn || data.checkoutRemindersOn else { return ("Tắt", "Tắt") }

        var display: [String] = []
        var spoken: [String] = []
        if data.remindersOn {
            let start = DayText.clock(hour: data.workStartHour, minute: data.workStartMinute)
            display.append(start)
            spoken.append("Vào làm lúc \(start)")
        }
        if data.checkoutRemindersOn {
            let end = DayText.clock(hour: data.workEndHour, minute: data.workEndMinute)
            display.append(end)
            spoken.append("Tan làm lúc \(end)")
        }
        let repeats = min(data.reminderRepeats, ReminderPlanner.maxRepeats)
        if repeats > 0 {
            let detail = "nhắc lại \(repeats) lần"
            display.append(detail)
            spoken.append(detail)
        }
        return (display.joined(separator: " · "), spoken.joined(separator: ", "))
    }

    static func lastBackup(_ date: Date?, now: Date, calendar: Calendar) -> String {
        guard let date else { return "Chưa sao lưu lần nào" }
        if now.timeIntervalSince(date) < 60 { return "Vừa xong" }

        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)
        ).day ?? 0
        switch days {
        case 0: return "Hôm nay"
        case 1: return "Hôm qua"
        case 2..<365: return "\(days) ngày trước"
        default:
            var gregorian = Calendar(identifier: .gregorian)
            gregorian.timeZone = calendar.timeZone
            return backupDay(gregorian.dayKey(for: date))
        }
    }

    static func restoreConfirmation(count: Int, firstDay: DayKey?, lastDay: DayKey?) -> String {
        let summary: String
        if let firstDay, let lastDay, count > 0 {
            summary = "Bản sao lưu gồm \(count) ngày có mặt, từ \(backupDay(firstDay)) đến \(backupDay(lastDay))."
        } else {
            summary = "Bản sao lưu này chưa có ngày có mặt nào, chỉ gồm cài đặt."
        }
        return "\(summary) Toàn bộ dữ liệu hiện tại trên máy sẽ bị thay thế và không thể hoàn tác."
    }

    static func restoreSuccess(count: Int) -> String {
        if count == 0 {
            return "Đã khôi phục toàn bộ cài đặt từ bản sao lưu."
        }
        return "Đã khôi phục \(count) ngày có mặt cùng toàn bộ ảnh, video và cài đặt của bạn."
    }

    /// Các khoá ngày trong bản sao lưu đã có dạng yyyy-MM-dd.
    private static func backupDay(_ day: DayKey) -> String {
        day.split(separator: "-").reversed().joined(separator: "/")
    }
}
