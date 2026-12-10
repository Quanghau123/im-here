import Foundation

struct CarePrompt: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case missed, forgotCheckOut
    }

    let dayKey: DayKey
    let weekday: Int
    let daysAgo: Int
    let variant: Int
    let kind: Kind

    static func make(
        data: AttendanceData, dismissedKeys: [DayKey], today: Date, calendar: Calendar
    ) -> CarePrompt? {
        guard StreakRules.isDue(data, day: today, calendar: calendar),
              let firstDay = data.checkins.keys.min(),
              data.checkins[calendar.dayKey(for: today)]?.checkOut?.photoFile == nil
        else { return nil }

        let todayStart = calendar.startOfDay(for: today)
        for daysAgo in 1...3 {
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: todayStart),
                  StreakRules.isDue(data, day: day, calendar: calendar)
            else { continue }
            let key = calendar.dayKey(for: day)
            let checkIn = data.checkins[key]
            guard key >= firstDay, !dismissedKeys.contains(key), checkIn?.checkOut?.photoFile == nil
            else { return nil }
            let ordinal = calendar.ordinality(of: .day, in: .era, for: day) ?? 0
            return CarePrompt(
                dayKey: key, weekday: calendar.component(.weekday, from: day),
                daysAgo: daysAgo, variant: ordinal % 4,
                kind: checkIn == nil ? .missed : .forgotCheckOut
            )
        }
        return nil
    }

    var message: String {
        let day = daysAgo == 1 ? "Hôm qua" : DayText.weekdayName(weekday)
        let variants: [String] = switch kind {
        case .missed: [
            "\(day) nghỉ ngơi có khoẻ không? Chào mừng quay lại nhé.",
            "\(day) không thấy bạn ghé. Hôm nay cứ bắt nhịp lại nhẹ nhàng nha.",
            "\(day) bận quá hay nghỉ thế? Mừng bạn trở lại hôm nay.",
            "Mình vẫn ở đây chờ. Hôm nay mình bắt đầu nhịp mới thật êm nhé.",
        ]
        case .forgotCheckOut: [
            "\(day) về vội quên chụp ra về rồi nhỉ? Hôm nay nhớ nhắn lúc tan nhé.",
            "\(day) tan làm quên chụp lúc về hả? Không sao đâu, chuỗi vẫn giữ nguyên.",
            "\(day) về sớm mà quên chào mình rồi. Nay tan làm nhớ chụp nhé.",
            "\(day) chưa kịp chụp lúc về — chuỗi vẫn còn, hôm nay làm trọn vẹn nha.",
        ]
        }
        return variants[variant]
    }

    var widgetMessage: String {
        switch kind {
        case .missed:
            daysAgo == 1 ? "Hôm qua ổn không?" : "\(DayText.weekdayName(weekday)) có ổn không?"
        case .forgotCheckOut:
            daysAgo == 1 ? "Qua quên chụp ra nhỉ?" : "\(weekday == 1 ? "CN" : "T\(weekday)") quên chụp ra nhỉ?"
        }
    }

    static func dismissedKeys(in value: String) -> [DayKey] {
        value.split(separator: ",").map(String.init)
    }

    static func dismiss(_ key: DayKey, in value: String, today: Date, calendar: Calendar) -> String {
        let recent = recentDismissedKeys(in: value, today: today, calendar: calendar)
        return Set(recent + [key]).sorted().joined(separator: ",")
    }

    static func recentDismissedKeys(in value: String, today: Date, calendar: Calendar) -> [DayKey] {
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: today).map { calendar.dayKey(for: $0) }
        return dismissedKeys(in: value).filter { $0 >= (weekAgo ?? "") }
    }
}
