import Foundation

/// Một ngày trong lưới lịch sử.
struct HistoryDay: Identifiable, Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case photo(CheckIn)
        case off
        case missed
        case nonWork
        case today
        case future
    }

    let key: DayKey
    let day: Int
    let kind: Kind

    var id: DayKey { key }
}

/// Một tháng trong màn Lịch sử, kèm số ô trống đầu tháng (tuần bắt đầu Thứ Hai).
struct HistoryMonth: Identifiable, Equatable, Sendable {
    let year: Int
    let month: Int
    let title: String
    let leadingBlanks: Int
    let days: [HistoryDay]

    var id: String { "\(year)-\(month)" }
}

/// Dựng dữ liệu lưới lịch sử theo tháng — hàm thuần.
enum HistoryPlan {
    static let maxMonths = 120

    /// Danh sách tháng từ tháng có check-in đầu tiên tới tháng hiện tại (mới nhất trên cùng).
    /// Rỗng nếu chưa có check-in nào. Tháng hiện tại chỉ hiện tới hết tuần hiện tại (Thứ Hai…Chủ Nhật).
    static func months(data: AttendanceData, today: Date, calendar: Calendar) -> [HistoryMonth] {
        let todayStart = calendar.startOfDay(for: today)
        let validDates = data.checkins.keys
            .compactMap { calendar.date(for: $0) }
            .filter { $0 <= todayStart }
        guard let earliest = validDates.min() else { return [] }

        let currentParts = calendar.dateComponents([.year, .month, .day], from: todayStart)
        let earliestParts = calendar.dateComponents([.year, .month], from: earliest)
        guard let currentYear = currentParts.year,
              let currentMonth = currentParts.month,
              let todayDay = currentParts.day,
              let earliestYear = earliestParts.year,
              let earliestMonth = earliestParts.month
        else { return [] }

        var result: [HistoryMonth] = []
        var year = currentYear
        var month = currentMonth

        while result.count < maxMonths && (year > earliestYear || (year == earliestYear && month >= earliestMonth)) {
            if let built = buildMonth(
                year: year,
                month: month,
                currentYear: currentYear,
                isCurrentMonth: year == currentYear && month == currentMonth,
                todayStart: todayStart,
                todayDay: todayDay,
                earliest: earliest,
                data: data,
                calendar: calendar
            ) {
                result.append(built)
            }
            if month == 1 {
                year -= 1
                month = 12
            } else {
                month -= 1
            }
        }
        return result
    }

    private static func buildMonth(
        year: Int,
        month: Int,
        currentYear: Int,
        isCurrentMonth: Bool,
        todayStart: Date,
        todayDay: Int,
        earliest: Date,
        data: AttendanceData,
        calendar: Calendar
    ) -> HistoryMonth? {
        guard let firstOfMonth = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let dayRange = calendar.range(of: .day, in: .month, for: firstOfMonth)
        else { return nil }

        let daysInMonth = dayRange.count
        let leadingBlanks = mondayBasedColumn(for: firstOfMonth, calendar: calendar)
        let lastDay: Int
        if isCurrentMonth {
            let todayCol = mondayBasedColumn(for: todayStart, calendar: calendar)
            lastDay = min(daysInMonth, todayDay + (6 - todayCol))
        } else {
            lastDay = daysInMonth
        }

        var days: [HistoryDay] = []
        days.reserveCapacity(lastDay)
        for day in 1...lastDay {
            guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) else {
                continue
            }
            let key = calendar.dayKey(for: date)
            let kind = dayKind(
                date: date,
                key: key,
                todayStart: todayStart,
                earliest: earliest,
                data: data,
                calendar: calendar
            )
            days.append(HistoryDay(key: key, day: day, kind: kind))
        }

        return HistoryMonth(
            year: year,
            month: month,
            title: DayText.monthTitle(year: year, month: month, currentYear: currentYear),
            leadingBlanks: leadingBlanks,
            days: days
        )
    }

    private static func dayKind(
        date: Date,
        key: DayKey,
        todayStart: Date,
        earliest: Date,
        data: AttendanceData,
        calendar: Calendar
    ) -> HistoryDay.Kind {
        if let checkIn = data.checkins[key] {
            return .photo(checkIn)
        }
        if date > todayStart {
            return .future
        }
        if data.offDays.contains(key) {
            return .off
        }
        if date == todayStart {
            return StreakRules.isDue(data, day: date, calendar: calendar) ? .today : .nonWork
        }
        if date >= earliest, StreakRules.isDue(data, day: date, calendar: calendar) {
            return .missed
        }
        return .nonWork
    }

    /// 0 = Thứ Hai … 6 = Chủ Nhật.
    private static func mondayBasedColumn(for date: Date, calendar: Calendar) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7
    }
}
