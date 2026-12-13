import Foundation

public struct FriendStatsPerson: Identifiable, Equatable, Sendable {
    public let id: String
    public let displayName: String
    public let username: String

    public init(id: String, displayName: String, username: String) {
        self.id = id
        self.displayName = displayName
        self.username = username
    }
}

public struct FriendMomentInput: Identifiable, Equatable, Sendable {
    public let id: String
    public let senderId: String
    public let caption: String
    public let createdAt: Date

    public init(id: String, senderId: String, caption: String, createdAt: Date) {
        self.id = id
        self.senderId = senderId
        self.caption = caption
        self.createdAt = createdAt
    }
}

public struct FriendDayGroup<Item: Identifiable & Sendable>: Identifiable, Sendable {
    public let dayKey: DayKey
    public let title: String
    public let items: [Item]

    public var id: DayKey { dayKey }
}

public struct FriendAttendanceSummary: Identifiable, Equatable, Sendable {
    public let person: FriendStatsPerson
    public let totalDays: Int
    public let completeDays: Int
    public let missingAllDays: [String]
    public let missingCheckInDays: [String]
    public let missingCheckOutDays: [String]

    public var id: String { person.id }
}

public enum FriendsStats {
    public static func formatDayBanner(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "Ngày %02d/%02d/%04d", parts.day ?? 1, parts.month ?? 1, parts.year ?? 2026)
    }

    public static func formatShortDayMonth(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.month, .day], from: date)
        return String(format: "%02d/%02d", parts.day ?? 1, parts.month ?? 1)
    }

    public static func groupMomentsByDay<Item: Identifiable & Sendable>(
        _ items: [Item],
        calendar: Calendar,
        createdAt: (Item) -> Date
    ) -> [FriendDayGroup<Item>] {
        var grouped: [DayKey: (date: Date, items: [Item])] = [:]
        for item in items {
            let date = createdAt(item)
            let key = calendar.dayKey(for: date)
            if var existing = grouped[key] {
                existing.items.append(item)
                grouped[key] = existing
            } else {
                grouped[key] = (date: calendar.startOfDay(for: date), items: [item])
            }
        }

        return grouped
            .sorted { $0.key > $1.key }
            .map { key, value in
                FriendDayGroup(
                    dayKey: key,
                    title: formatDayBanner(value.date, calendar: calendar),
                    items: value.items
                )
            }
    }

    public static func computeAttendanceStats(
        people: [FriendStatsPerson],
        moments: [FriendMomentInput],
        startDate: Date,
        endDate: Date,
        workdaysOnly: Bool,
        calendar: Calendar
    ) -> [FriendAttendanceSummary] {
        let start = calendar.startOfDay(for: startDate)
        let end = calendar.startOfDay(for: endDate)
        guard end >= start else { return [] }

        var daysToCheck: [(key: DayKey, label: String)] = []
        var cursor = start
        while cursor <= end {
            let weekday = calendar.component(.weekday, from: cursor) // 1=Sun, 2=Mon..6=Fri, 7=Sat
            if !workdaysOnly || (2...6).contains(weekday) {
                daysToCheck.append((calendar.dayKey(for: cursor), formatShortDayMonth(cursor, calendar: calendar)))
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }

        let byUserDay = Dictionary(grouping: moments) { moment in
            "\(moment.senderId)::\(calendar.dayKey(for: moment.createdAt))"
        }

        return people.map { person in
            var completeDays = 0
            var missingAll: [String] = []
            var missingIn: [String] = []
            var missingOut: [String] = []

            for day in daysToCheck {
                let list = byUserDay["\(person.id)::\(day.key)"] ?? []
                if list.isEmpty {
                    missingAll.append(day.label)
                } else if list.count == 1 {
                    let cap = list[0].caption.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if cap.contains("ra về") {
                        missingIn.append(day.label)
                    } else {
                        missingOut.append(day.label)
                    }
                } else {
                    completeDays += 1
                }
            }

            return FriendAttendanceSummary(
                person: person,
                totalDays: daysToCheck.count,
                completeDays: completeDays,
                missingAllDays: missingAll,
                missingCheckInDays: missingIn,
                missingCheckOutDays: missingOut
            )
        }
    }

    public static func buildGroupShareLink(inviteCode: String) -> String {
        "imhere://join?code=\(inviteCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased())"
    }

    public static func extractInviteCode(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let components = URLComponents(string: trimmed),
           let code = components.queryItems?.first(where: { $0.name.lowercased() == "code" })?.value {
            let clean = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if clean.range(of: "^[A-Z0-9_-]{4,24}$", options: .regularExpression) != nil {
                return clean
            }
        }
        let clean = trimmed.uppercased()
        if clean.range(of: "^[A-Z0-9_-]{4,24}$", options: .regularExpression) != nil {
            return clean
        }
        return nil
    }
}
