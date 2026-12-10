import Foundation

/// Quy tắc streak — hàm thuần, port từ `src/streak.ts`.
public enum StreakRules {
    /// Số ngày tối đa đi lùi khi tính streak.
    static let maxLookbackDays = 3650

    /// Ngày này có phải ngày phải có mặt không: không nghỉ, và là ngày làm hoặc tăng ca đã đánh dấu.
    public static func isDue(_ data: AttendanceData, day: Date, calendar: Calendar) -> Bool {
        let key = calendar.dayKey(for: day)
        if data.offDays.contains(key) { return false }
        return data.workDays.contains(calendar.component(.weekday, from: day))
            || data.overtimeDays.contains(key)
    }

    /// Đi lùi từ hôm nay: có mặt +1; vắng ở ngày phải làm (không tính hôm nay) thì dừng; còn lại bỏ qua.
    public static func streak(_ data: AttendanceData, today: Date, calendar: Calendar) -> Int {
        let todayStart = calendar.startOfDay(for: today)
        var count = 0
        for offset in 0..<maxLookbackDays {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: todayStart) else { break }
            if data.checkins[calendar.dayKey(for: day)] != nil {
                count += 1
            } else if offset > 0, isDue(data, day: day, calendar: calendar) {
                break
            }
        }
        return count
    }

    /// Streak dài nhất theo cùng quy tắc, trong cùng cửa sổ 3650 ngày tính đến hôm nay
    /// (nên luôn ≥ `streak`). Check-in sau hôm nay bị bỏ qua.
    public static func bestStreak(_ data: AttendanceData, today: Date, calendar: Calendar) -> Int {
        let todayStart = calendar.startOfDay(for: today)
        let earliest = data.checkins.keys.compactMap { calendar.date(for: $0) }.min()
        guard let earliest,
              let span = calendar.dateComponents([.day], from: earliest, to: todayStart).day
        else { return 0 }

        var best = 0
        var run = 0
        for offset in stride(from: min(span, maxLookbackDays - 1), through: 0, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: todayStart) else { continue }
            if data.checkins[calendar.dayKey(for: day)] != nil {
                run += 1
                best = max(best, run)
            } else if offset > 0, isDue(data, day: day, calendar: calendar) {
                run = 0
            }
        }
        return best
    }

    /// Số phút so với giờ vào làm của cùng ngày (theo giờ:phút, bỏ qua giây). Âm = sớm, dương = muộn.
    public static func minutesFromStart(_ time: Date, data: AttendanceData, calendar: Calendar) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: time)
        let minuteOfDay = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        return minuteOfDay - (data.workStartHour * 60 + data.workStartMinute)
    }

    /// Giờ có mặt trung bình trong tháng chứa `inMonthOf`; `nil` nếu tháng chưa có ngày nào.
    public static func averageArrival(
        _ data: AttendanceData,
        inMonthOf reference: Date,
        calendar: Calendar
    ) -> (hour: Int, minute: Int)? {
        let month = calendar.dateComponents([.year, .month], from: reference)
        var total = 0
        var count = 0
        for (key, checkIn) in data.checkins {
            guard let day = calendar.date(for: key),
                  calendar.dateComponents([.year, .month], from: day) == month
            else { continue }
            let parts = calendar.dateComponents([.hour, .minute], from: checkIn.time)
            total += (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            count += 1
        }
        guard count > 0 else { return nil }
        let average = Int((Double(total) / Double(count)).rounded())
        return (hour: average / 60, minute: average % 60)
    }

    /// Số phút làm việc giữa giờ vào và giờ ra; `nil` nếu chưa ra về.
    public static func workedMinutes(_ checkIn: CheckIn) -> Int? {
        guard let checkOut = checkIn.checkOut else { return nil }
        return max(0, Int(checkOut.time.timeIntervalSince(checkIn.time) / 60))
    }

    /// Số phút làm việc trung bình trong tháng chứa `inMonthOf` (chỉ tính ngày có cả vào và ra);
    /// `nil` nếu tháng chưa có ngày nào có giờ ra.
    public static func averageWorkedMinutes(
        _ data: AttendanceData,
        inMonthOf reference: Date,
        calendar: Calendar
    ) -> Int? {
        let month = calendar.dateComponents([.year, .month], from: reference)
        var total = 0
        var count = 0
        for (key, checkIn) in data.checkins {
            guard let day = calendar.date(for: key),
                  calendar.dateComponents([.year, .month], from: day) == month,
                  let minutes = workedMinutes(checkIn)
            else { continue }
            total += minutes
            count += 1
        }
        guard count > 0 else { return nil }
        return Int((Double(total) / Double(count)).rounded())
    }
}
