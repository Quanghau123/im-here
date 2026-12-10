import Foundation
import Testing
import UIKit
@testable import ImHereFeature

/// Lịch cố định: gregorian, GMT+7. 2026-12-09 là Thứ Tư.
private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 7 * 3600) ?? .gmt
    calendar.locale = Locale(identifier: "vi_VN")
    return calendar
}()

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
        ?? .distantPast
}

private func makeData(
    checkins days: [DayKey] = [],
    off: Set<DayKey> = [],
    overtime: Set<DayKey> = []
) -> AttendanceData {
    var data = AttendanceData()
    for key in days {
        let time = calendar.date(for: key).map { $0.addingTimeInterval(9 * 3600) } ?? .distantPast
        data.checkins[key] = CheckIn(time: time, photoFile: "\(key).jpg")
    }
    data.offDays = off
    data.overtimeDays = overtime
    data.workStartHour = 9
    data.workStartMinute = 0
    return data
}

private func plan(_ data: AttendanceData, now: Date, days: Int = 14) -> [PlannedReminder] {
    ReminderPlanner.plan(data, now: now, calendar: calendar, days: days)
}

@Suite("ReminderPlanner")
struct ReminderPlannerTests {
    @Test func remindersOffGivesNothing() {
        var data = makeData()
        data.remindersOn = false
        #expect(plan(data, now: date(2026, 12, 9, 8)).isEmpty)
    }

    @Test func todayBeforeStartIsPlanned() {
        let result = plan(makeData(), now: date(2026, 12, 9, 8))
        #expect(result.first?.fireDate == date(2026, 12, 9, 9))
        #expect(result.first?.id == "imhere.reminder.2026-12-09")
    }

    @Test func todayAfterStartIsSkipped() {
        let result = plan(makeData(), now: date(2026, 12, 9, 9, 30))
        #expect(result.first?.id == "imhere.reminder.2026-12-10")
        #expect(!result.contains { $0.id == "imhere.reminder.2026-12-09" })
    }

    @Test func todayCheckedInIsSkipped() {
        let result = plan(makeData(checkins: ["2026-12-09"]), now: date(2026, 12, 9, 8))
        #expect(!result.contains { $0.id == "imhere.reminder.2026-12-09" })
        #expect(result.first?.id == "imhere.reminder.2026-12-10")
    }

    @Test func weekendsAreSkipped() {
        // Thứ Tư 9/12 → 14 ngày: có T7 12/12... (2026-12-12 là T7, 12-13 là CN)
        let ids = Set(plan(makeData(), now: date(2026, 12, 9, 8)).map(\.id))
        #expect(!ids.contains("imhere.reminder.2026-12-12"))
        #expect(!ids.contains("imhere.reminder.2026-12-13"))
        #expect(ids.contains("imhere.reminder.2026-12-14"))
    }

    @Test func offDayIsSkipped() {
        let result = plan(makeData(off: ["2026-12-10"]), now: date(2026, 12, 9, 8))
        #expect(!result.contains { $0.id == "imhere.reminder.2026-12-10" })
        #expect(result.contains { $0.id == "imhere.reminder.2026-12-11" })
    }

    @Test func overtimeSaturdayIsPlanned() {
        let result = plan(makeData(overtime: ["2026-12-12"]), now: date(2026, 12, 9, 8))
        let saturday = result.first { $0.id == "imhere.reminder.2026-12-12" }
        #expect(saturday?.fireDate == date(2026, 12, 12, 9))
    }

    @Test func coversAtMostFourteenDays() {
        var data = makeData()
        data.workDays = [1, 2, 3, 4, 5, 6, 7]
        let result = plan(data, now: date(2026, 12, 9, 8))
        #expect(result.count == 14)
        #expect(result.last?.id == "imhere.reminder.2026-12-22")
        #expect(plan(data, now: date(2026, 12, 9, 8), days: 3).count == 3)
    }

    @Test func idsAreWellFormedAndSorted() {
        let result = plan(makeData(), now: date(2026, 12, 9, 8))
        #expect(!result.isEmpty)
        for reminder in result {
            #expect(reminder.id.hasPrefix("imhere.reminder."))
            let key = String(reminder.id.dropFirst("imhere.reminder.".count))
            #expect(calendar.date(for: key) != nil)
            #expect(calendar.dayKey(for: reminder.fireDate) == key)
        }
        let dates = result.map(\.fireDate)
        #expect(dates == dates.sorted())
    }

    @Test func bodyWithStreak() {
        // Có mặt T2 7/12 và T3 8/12 → streak 2 vào sáng thứ Tư.
        let data = makeData(checkins: ["2026-12-07", "2026-12-08"])
        let result = plan(data, now: date(2026, 12, 9, 8))
        #expect(result.first?.body == "Streak 2 ngày đang chờ bạn đó.")
    }

    @Test func bodyWithoutStreak() {
        let result = plan(makeData(), now: date(2026, 12, 9, 8))
        #expect(result.first?.body == "Chưa thấy bạn đâu, giữ thẻ để có mặt nhé.")
    }

    // MARK: - Nhắc ra về

    @Test func checkoutReminderPlannedOnlyForTodayWhenCheckedInAndBeforeWorkEnd() throws {
        var data = makeData(checkins: ["2026-12-09"])
        data.checkoutRemindersOn = true
        data.workEndHour = 18
        data.workEndMinute = 0

        let result = plan(data, now: date(2026, 12, 9, 10, 0))
        let outReminders = result.filter { $0.id.hasPrefix("imhere.reminder.out.") }
        #expect(outReminders.count == 1)
        let reminder = try #require(outReminders.first)
        #expect(reminder.id == "imhere.reminder.out.2026-12-09")
        #expect(reminder.id.hasPrefix(ReminderPlanner.idPrefix))
        #expect(reminder.fireDate == date(2026, 12, 9, 18, 0))
        #expect(reminder.body == "Tới giờ về rồi, giữ thẻ để ra về nhé.")

        // Đứng trước nhắc vào của ngày mai theo thứ tự thời gian.
        #expect(result.first == reminder)
        let dates = result.map(\.fireDate)
        #expect(dates == dates.sorted())
    }

    @Test func checkoutReminderOffGivesNoCheckoutReminder() {
        var data = makeData(checkins: ["2026-12-09"])
        data.checkoutRemindersOn = false

        let result = plan(data, now: date(2026, 12, 9, 10, 0))
        #expect(!result.contains { $0.id.hasPrefix("imhere.reminder.out.") })
    }

    @Test func checkoutReminderSkippedWhenNotCheckedInToday() {
        var data = makeData()
        data.checkoutRemindersOn = true

        let result = plan(data, now: date(2026, 12, 9, 10, 0))
        #expect(!result.contains { $0.id.hasPrefix("imhere.reminder.out.") })
    }

    @Test func checkoutReminderSkippedWhenAlreadyCheckedOutToday() {
        var data = makeData(checkins: ["2026-12-09"])
        data.checkins["2026-12-09"]?.checkOut = CheckOut(time: date(2026, 12, 9, 16, 30))
        data.checkoutRemindersOn = true

        let result = plan(data, now: date(2026, 12, 9, 17, 0))
        #expect(!result.contains { $0.id.hasPrefix("imhere.reminder.out.") })
    }

    @Test func checkoutReminderSkippedAfterWorkEnd() {
        var data = makeData(checkins: ["2026-12-09"])
        data.checkoutRemindersOn = true
        data.workEndHour = 18
        data.workEndMinute = 0

        #expect(!plan(data, now: date(2026, 12, 9, 18, 0)).contains { $0.id.hasPrefix("imhere.reminder.out.") })
        #expect(!plan(data, now: date(2026, 12, 9, 18, 30)).contains { $0.id.hasPrefix("imhere.reminder.out.") })
    }

    @Test func checkoutReminderStillWorksWhenCheckInRemindersAreOff() {
        var data = makeData(checkins: ["2026-12-09"])
        data.remindersOn = false
        data.checkoutRemindersOn = true

        let result = plan(data, now: date(2026, 12, 9, 10, 0))
        #expect(result.count == 1)
        #expect(result.first?.id == "imhere.reminder.out.2026-12-09")
        #expect(result.first?.fireDate == date(2026, 12, 9, 18, 0))
    }
}

@Suite("SimulatorSelfie")
struct SimulatorSelfieTests {
    @Test func imageIs900By1200Pixels() {
        let image = SimulatorSelfie.make(at: date(2026, 12, 9, 8, 5))
        #expect(Int(image.size.width * image.scale) == 900)
        #expect(Int(image.size.height * image.scale) == 1200)
        #expect(image.cgImage?.width == 900)
        #expect(image.cgImage?.height == 1200)
    }

    @Test func checkOutSelfieDiffersFromCheckInSelfie() {
        let day = date(2026, 12, 9, 8, 5)
        let inData = SimulatorSelfie.make(at: day, isCheckOut: false).pngData()
        let outData = SimulatorSelfie.make(at: day, isCheckOut: true).pngData()
        #expect(inData != nil)
        #expect(outData != nil)
        #expect(inData != outData)
    }
}
