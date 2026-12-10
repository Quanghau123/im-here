import Foundation

/// Một thẻ trong cuộn phim màn Hôm nay.
enum FilmItem: Identifiable, Equatable, Sendable {
    case photo(DayKey, CheckIn, label: String)
    case off(DayKey, label: String)
    case missed(DayKey, label: String)
    case today
    /// Ngày phải làm kế tiếp: "Mai" hoặc tên thứ.
    case next(DayKey, label: String)

    static let todayID = "today"

    var id: String {
        switch self {
        case let .photo(key, _, _), let .off(key, _), let .missed(key, _): key
        case .today: Self.todayID
        case let .next(key, _): "next-\(key)"
        }
    }
}

/// Dựng danh sách thẻ cuộn phim — hàm thuần.
enum FilmStripPlan {
    static let maxPastDays = 14
    /// Giới hạn số ngày đi lùi / đi tới để không lặp vô hạn.
    static let maxLookback = 366
    static let maxLookahead = 14

    /// Tối đa 14 ngày đã qua gần nhất (có mặt / nghỉ / vắng, cũ → mới), thẻ hôm nay, rồi ngày phải làm kế tiếp.
    /// Ngày không phải ngày làm mà không có mặt bị bỏ; trước lần có mặt đầu tiên không tính là vắng.
    static func items(data: AttendanceData, today: Date, calendar: Calendar) -> [FilmItem] {
        let todayStart = calendar.startOfDay(for: today)
        var past: [FilmItem] = []

        if let earliest = data.checkins.keys.compactMap({ calendar.date(for: $0) }).min() {
            for offset in 1...maxLookback {
                guard past.count < maxPastDays,
                      let day = calendar.date(byAdding: .day, value: -offset, to: todayStart),
                      day >= earliest
                else { break }
                let key = calendar.dayKey(for: day)
                let label = DayText.short(day, calendar: calendar)
                if let checkIn = data.checkins[key] {
                    past.append(.photo(key, checkIn, label: label))
                } else if data.offDays.contains(key) {
                    past.append(.off(key, label: label))
                } else if StreakRules.isDue(data, day: day, calendar: calendar) {
                    past.append(.missed(key, label: label))
                }
            }
        }

        var items = Array(past.reversed())
        items.append(.today)
        if let next = nextDue(data: data, after: todayStart, calendar: calendar) {
            items.append(next)
        }
        return items
    }

    private static func nextDue(data: AttendanceData, after todayStart: Date, calendar: Calendar) -> FilmItem? {
        for offset in 1...maxLookahead {
            guard let day = calendar.date(byAdding: .day, value: offset, to: todayStart) else { continue }
            if StreakRules.isDue(data, day: day, calendar: calendar) {
                let label = offset == 1 ? "Mai" : DayText.weekdayName(calendar.component(.weekday, from: day))
                return .next(calendar.dayKey(for: day), label: label)
            }
        }
        return nil
    }
}
