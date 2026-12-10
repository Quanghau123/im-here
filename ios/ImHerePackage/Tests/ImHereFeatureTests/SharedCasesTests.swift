import Foundation
import Testing
@testable import ImHereFeature

@Suite("Shared Android and iOS business rules")
struct SharedCasesTests {
    @Test(arguments: try Fixture.load())
    fileprivate func matchesSharedCase(_ fixture: Fixture) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: fixture.timeZone))
        calendar.locale = Locale(identifier: "vi_VN")

        let data = fixture.data
        let now = fixture.now
        switch fixture.expect {
        case .streak(let checks):
            for check in checks {
                try check.verify(fixture, calendar: calendar)
            }
            if let expected = fixture.expectedFlameState {
                #expect(StreakRules.flameState(data, today: now, calendar: calendar) == expected.state)
            }
        case .today(let expected):
            let state = TodayState.make(data: data, now: now, calendar: calendar)
            #expect(String(describing: state.kind) == expected.kind)
            #expect(state.status == expected.status)
            #expect(state.bigDisplay == expected.bigDisplay)
            #expect(String(describing: state.displayMode) == expected.displayMode)
            #expect(state.action.map { String(describing: $0) } == expected.action)
            #expect(state.action?.title == expected.actionTitle)
            #expect(state.canHoldToCheckIn == expected.canHoldToCheckIn)
            #expect(state.canHoldToCheckOut == expected.canHoldToCheckOut)
            #expect(state.canHold == (expected.canHoldToCheckIn || expected.canHoldToCheckOut))
            #expect(state.canCheckIn == expected.canHoldToCheckIn)
            #expect(state.isNearWorkEnd == expected.isNearWorkEnd)
            if let arrival = expected.arrival {
                let checkIn = try #require(data.checkins[calendar.dayKey(for: now)])
                let time = try #require(checkIn.arrivalTime)
                let minutes = StreakRules.minutesFromStart(time, data: data, calendar: calendar)
                #expect(TodayState.arrival(minutes) == arrival)
            }
        case .reminders(let expected):
            let reminders = if let days = fixture.days {
                ReminderPlanner.plan(data, now: now, calendar: calendar, days: days)
            } else {
                ReminderPlanner.plan(data, now: now, calendar: calendar)
            }
            #expect(reminders == expected.reminders.map {
                PlannedReminder(id: $0.id, fireDate: $0.fireDate, body: $0.body, usesAlarm: $0.usesAlarm ?? false)
            })
        }
    }
}

private struct Fixture: Decodable, Sendable, CustomTestStringConvertible {
    enum Area: String, Decodable {
        case streak, today, reminders
    }

    enum Expectation: Sendable {
        case streak([StreakCheck])
        case today(TodayExpectation)
        case reminders(ReminderExpectation)
    }

    enum FlameExpectation: String, Decodable, Sendable {
        case empty, missingOutToday, missingOutPast, missingInPast, full

        var state: StreakFlameState {
            switch self {
            case .empty: .empty
            case .missingOutToday: .half(.missingOut, isToday: true)
            case .missingOutPast: .half(.missingOut, isToday: false)
            case .missingInPast: .half(.missingIn, isToday: false)
            case .full: .full
            }
        }
    }

    let id: String
    let timeZone: String
    let now: Date
    let data: AttendanceData
    let days: Int?
    let reference: Date?
    let dayKey: String?
    let minutes: Int?
    let expect: Expectation
    let expectedFlameState: FlameExpectation?

    var testDescription: String { id }

    private enum CodingKeys: String, CodingKey {
        case id, area, timeZone, now, data, days, reference, dayKey, minutes, expect, expectedFlameState
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        id = try fields.decode(String.self, forKey: .id)
        timeZone = try fields.decode(String.self, forKey: .timeZone)
        now = try fields.decode(Date.self, forKey: .now)
        data = try fields.decode(AttendanceData.self, forKey: .data)
        days = try fields.decodeIfPresent(Int.self, forKey: .days)
        reference = try fields.decodeIfPresent(Date.self, forKey: .reference)
        dayKey = try fields.decodeIfPresent(String.self, forKey: .dayKey)
        minutes = try fields.decodeIfPresent(Int.self, forKey: .minutes)
        expectedFlameState = try fields.decodeIfPresent(FlameExpectation.self, forKey: .expectedFlameState)

        switch try fields.decode(Area.self, forKey: .area) {
        case .streak:
            let expected = try fields.nestedContainer(keyedBy: StreakCheck.Field.self, forKey: .expect)
            guard !expected.allKeys.isEmpty else {
                throw DecodingError.dataCorruptedError(forKey: .expect, in: fields, debugDescription: "No streak checks for \(id)")
            }
            expect = .streak(try expected.allKeys.map { try StreakCheck($0, in: expected) })
        case .today:
            expect = .today(try fields.decode(TodayExpectation.self, forKey: .expect))
        case .reminders:
            expect = .reminders(try fields.decode(ReminderExpectation.self, forKey: .expect))
        }
    }

    static func load() throws -> [Fixture] {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let file = root.appendingPathComponent("shared/test-cases.json")
        let document = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        try #require(document["version"] as? Int == 1)
        let cases = try #require(document["cases"] as? [[String: Any]])
        try #require(!cases.isEmpty)

        let fixtures = try cases.map { entry in
            let zoneID = try #require(entry["timeZone"] as? String)
            let timeZone = try #require(TimeZone(identifier: zoneID))
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.timeZone = timeZone
            formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"

            // Reuse the stored model with the fixture's local timestamp format.
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .formatted(formatter)
            return try decoder.decode(Fixture.self, from: JSONSerialization.data(withJSONObject: entry))
        }
        try #require(Set(fixtures.map(\.id)).count == fixtures.count)
        return fixtures
    }
}

private enum StreakCheck: Sendable {
    enum Field: String, CodingKey {
        case streak, bestStreak, isDue, minutesFromStart, averageArrival, workedMinutes
        case averageWorkedMinutes, weekWorkedMinutes, monthAttendance, dayKey, dayStart, shortDuration
    }

    struct Arrival: Decodable, Equatable, Sendable {
        let hour: Int
        let minute: Int
    }

    struct MonthAttendance: Decodable, Equatable, Sendable {
        let present: Int
        let required: Int
    }

    case streak(Int)
    case bestStreak(Int)
    case isDue(Bool)
    case minutesFromStart(Int)
    case averageArrival(Arrival?)
    case workedMinutes(Int?)
    case averageWorkedMinutes(Int?)
    case weekWorkedMinutes(Int)
    case monthAttendance(MonthAttendance)
    case dayKey(String)
    case dayStart(Date?)
    case shortDuration(String)

    init(_ field: Field, in expected: KeyedDecodingContainer<Field>) throws {
        self = switch field {
        case .streak: .streak(try expected.decode(Int.self, forKey: field))
        case .bestStreak: .bestStreak(try expected.decode(Int.self, forKey: field))
        case .isDue: .isDue(try expected.decode(Bool.self, forKey: field))
        case .minutesFromStart: .minutesFromStart(try expected.decode(Int.self, forKey: field))
        case .averageArrival: .averageArrival(try expected.decodeIfPresent(Arrival.self, forKey: field))
        case .workedMinutes: .workedMinutes(try expected.decodeIfPresent(Int.self, forKey: field))
        case .averageWorkedMinutes: .averageWorkedMinutes(try expected.decodeIfPresent(Int.self, forKey: field))
        case .weekWorkedMinutes: .weekWorkedMinutes(try expected.decode(Int.self, forKey: field))
        case .monthAttendance: .monthAttendance(try expected.decode(MonthAttendance.self, forKey: field))
        case .dayKey: .dayKey(try expected.decode(String.self, forKey: field))
        case .dayStart: .dayStart(try expected.decodeIfPresent(Date.self, forKey: field))
        case .shortDuration: .shortDuration(try expected.decode(String.self, forKey: field))
        }
    }

    func verify(_ fixture: Fixture, calendar: Calendar) throws {
        let data = fixture.data
        let now = fixture.now
        let reference = fixture.reference ?? now
        switch self {
        case .streak(let expected):
            #expect(StreakRules.streak(data, today: now, calendar: calendar) == expected)
        case .bestStreak(let expected):
            #expect(StreakRules.bestStreak(data, today: now, calendar: calendar) == expected)
        case .isDue(let expected):
            #expect(StreakRules.isDue(data, day: now, calendar: calendar) == expected)
        case .minutesFromStart(let expected):
            #expect(StreakRules.minutesFromStart(now, data: data, calendar: calendar) == expected)
        case .averageArrival(let expected):
            let average = StreakRules.averageArrival(data, inMonthOf: reference, calendar: calendar)
            #expect(average.map { Arrival(hour: $0.hour, minute: $0.minute) } == expected)
        case .workedMinutes(let expected):
            let checkIn = try #require(data.checkins[calendar.dayKey(for: now)])
            #expect(StreakRules.workedMinutes(checkIn) == expected)
        case .averageWorkedMinutes(let expected):
            #expect(StreakRules.averageWorkedMinutes(data, inMonthOf: reference, calendar: calendar) == expected)
        case .weekWorkedMinutes(let expected):
            #expect(StreakRules.weekWorkedMinutes(data, weekOf: reference, now: now, calendar: calendar) == expected)
        case .monthAttendance(let expected):
            let result = StreakRules.monthAttendance(data, monthOf: reference, today: now, calendar: calendar)
            #expect(MonthAttendance(present: result.present, required: result.required) == expected)
        case .dayKey(let expected):
            #expect(calendar.dayKey(for: now) == expected)
        case .dayStart(let expected):
            let key = fixture.dayKey ?? calendar.dayKey(for: now)
            #expect(calendar.date(for: key) == expected)
        case .shortDuration(let expected):
            let minutes = try #require(fixture.minutes)
            #expect(DayText.shortDuration(minutes: minutes) == expected)
        }
    }
}

private struct TodayExpectation: Decodable, Sendable {
    let kind: String
    let status: String
    let bigDisplay: String
    let displayMode: String
    let action: String?
    let actionTitle: String?
    let canHoldToCheckIn: Bool
    let canHoldToCheckOut: Bool
    let isNearWorkEnd: Bool
    let arrival: String?
}

private struct ReminderExpectation: Decodable, Sendable {
    struct Reminder: Decodable, Sendable {
        let id: String
        let fireDate: Date
        let body: String
        let usesAlarm: Bool?
    }

    let reminders: [Reminder]
}
