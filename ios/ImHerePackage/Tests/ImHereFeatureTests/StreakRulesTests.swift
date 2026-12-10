import Foundation
import Testing
@testable import ImHereFeature

/// Lịch cố định để test không phụ thuộc máy: gregorian, GMT+7. 2026-12-09 là Thứ Tư.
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

/// Dữ liệu với các ngày đã có mặt (khoá "yyyy-MM-dd"), giờ có mặt 09:00.
private func makeData(
    checkins days: [DayKey] = [],
    workDays: Set<Int> = [2, 3, 4, 5, 6],
    off: Set<DayKey> = [],
    overtime: Set<DayKey> = []
) -> AttendanceData {
    var data = AttendanceData()
    for key in days {
        let time = calendar.date(for: key).map { $0.addingTimeInterval(9 * 3600) } ?? .distantPast
        data.checkins[key] = CheckIn(time: time, photoFile: "\(key).jpg")
    }
    data.workDays = workDays
    data.offDays = off
    data.overtimeDays = overtime
    return data
}

private let wed = date(2026, 12, 9)
private let mon = date(2026, 12, 14)

@Suite("StreakRules")
struct StreakRulesTests {
    // MARK: - Port từ src/streak.test.ts

    @Test func threeConsecutiveWorkDays() {
        let data = makeData(checkins: ["2026-12-07", "2026-12-08", "2026-12-09"])
        #expect(StreakRules.streak(data, today: wed, calendar: calendar) == 3)
    }

    @Test func todayNotCheckedInYetDoesNotBreak() {
        let data = makeData(checkins: ["2026-12-07", "2026-12-08"])
        #expect(StreakRules.streak(data, today: wed, calendar: calendar) == 2)
    }

    @Test func forgottenWorkDayBreaks() {
        let data = makeData(checkins: ["2026-12-07", "2026-12-09"])
        #expect(StreakRules.streak(data, today: wed, calendar: calendar) == 1)
    }

    @Test func weekendDoesNotBreak() {
        let data = makeData(checkins: ["2026-12-11", "2026-12-14"])
        #expect(StreakRules.streak(data, today: mon, calendar: calendar) == 2)
    }

    @Test func manualOffDayDoesNotBreak() {
        let data = makeData(checkins: ["2026-12-07", "2026-12-09"], off: ["2026-12-08"])
        #expect(StreakRules.streak(data, today: wed, calendar: calendar) == 2)
    }

    @Test func markedOvertimeWithoutCheckInBreaks() {
        let data = makeData(checkins: ["2026-12-11", "2026-12-14"], overtime: ["2026-12-13"])
        #expect(StreakRules.streak(data, today: mon, calendar: calendar) == 1)
    }

    @Test func checkInOnNonWorkDayCounts() {
        let data = makeData(checkins: ["2026-12-11", "2026-12-13", "2026-12-14"])
        #expect(StreakRules.streak(data, today: mon, calendar: calendar) == 3)
    }

    @Test func dayKeyIsZeroPadded() {
        #expect(calendar.dayKey(for: date(2026, 1, 5)) == "2026-01-05")
    }

    // MARK: - Bổ sung cho streak / isDue

    @Test func streakIgnoresTimeOfDayOfToday() {
        let data = makeData(checkins: ["2026-12-08", "2026-12-09"])
        #expect(StreakRules.streak(data, today: date(2026, 12, 9, 23, 59), calendar: calendar) == 2)
    }

    @Test func streakIsZeroWithoutCheckIns() {
        #expect(StreakRules.streak(makeData(), today: wed, calendar: calendar) == 0)
    }

    @Test func isDueRules() {
        let data = makeData(off: ["2026-12-08"], overtime: ["2026-12-13"])
        #expect(StreakRules.isDue(data, day: wed, calendar: calendar))                 // Thứ Tư, ngày làm
        #expect(!StreakRules.isDue(data, day: date(2026, 12, 8), calendar: calendar))  // ngày làm nhưng nghỉ
        #expect(!StreakRules.isDue(data, day: date(2026, 12, 12), calendar: calendar)) // Thứ Bảy
        #expect(StreakRules.isDue(data, day: date(2026, 12, 13), calendar: calendar))  // Chủ Nhật tăng ca
    }

    @Test func offBeatsOvertimeInIsDue() {
        let data = makeData(off: ["2026-12-09"], overtime: ["2026-12-09"])
        #expect(!StreakRules.isDue(data, day: wed, calendar: calendar))
    }

    // MARK: - bestStreak

    @Test func bestStreakFindsLongestPastRun() {
        // T3 T4 T5 (3) → quên T6 → quên T2 → T3 T4 (2, đang chạy)
        let data = makeData(checkins: [
            "2026-12-01", "2026-12-02", "2026-12-03",
            "2026-12-08", "2026-12-09",
        ])
        #expect(StreakRules.streak(data, today: wed, calendar: calendar) == 2)
        #expect(StreakRules.bestStreak(data, today: wed, calendar: calendar) == 3)
    }

    @Test func bestStreakIncludesCurrentRun() {
        // T3 (1) → quên T4, T5 → T6 T2 T3 T4 (4, đang chạy; cuối tuần bỏ qua)
        let data = makeData(checkins: ["2026-12-01", "2026-12-04", "2026-12-07", "2026-12-08", "2026-12-09"])
        #expect(StreakRules.bestStreak(data, today: wed, calendar: calendar) == 4)
    }

    @Test func bestStreakSkipsWeekendsAndOffDays() {
        // T5, T6, (T7 CN nghỉ), T2 bỏ qua vì nghỉ, T3
        let data = makeData(
            checkins: ["2026-12-03", "2026-12-04", "2026-12-08"],
            off: ["2026-12-07"]
        )
        #expect(StreakRules.bestStreak(data, today: wed, calendar: calendar) == 3)
    }

    @Test func bestStreakBrokenByMarkedOvertime() {
        let data = makeData(
            checkins: ["2026-12-10", "2026-12-11", "2026-12-14"],
            overtime: ["2026-12-13"]
        )
        let thu = date(2026, 12, 17)
        // 12-14 đứng riêng (1) vì 12-13 tăng ca bị vắng; 12-10 + 12-11 = 2.
        #expect(StreakRules.bestStreak(data, today: thu, calendar: calendar) == 2)
    }

    @Test func bestStreakIsZeroWithoutCheckIns() {
        #expect(StreakRules.bestStreak(makeData(), today: wed, calendar: calendar) == 0)
    }

    @Test func bestStreakIgnoresCheckInsAfterToday() {
        let data = makeData(checkins: ["2026-12-09", "2026-12-10", "2026-12-11"])
        #expect(StreakRules.bestStreak(data, today: wed, calendar: calendar) == 1)
    }

    // MARK: - minutesFromStart

    @Test func minutesFromStartEarly() {
        let data = makeData()
        #expect(StreakRules.minutesFromStart(date(2026, 12, 9, 8, 37), data: data, calendar: calendar) == -23)
    }

    @Test func minutesFromStartLate() {
        var data = makeData()
        data.workStartHour = 8
        data.workStartMinute = 30
        #expect(StreakRules.minutesFromStart(date(2026, 12, 9, 9, 5), data: data, calendar: calendar) == 35)
    }

    @Test func minutesFromStartOnTime() {
        let data = makeData()
        #expect(StreakRules.minutesFromStart(date(2026, 12, 9, 9, 0), data: data, calendar: calendar) == 0)
    }

    // MARK: - averageArrival

    @Test func averageArrivalInMonth() throws {
        var data = makeData()
        data.checkins["2026-12-07"] = CheckIn(time: date(2026, 12, 7, 8, 30), photoFile: "a.jpg")
        data.checkins["2026-12-08"] = CheckIn(time: date(2026, 12, 8, 9, 10), photoFile: "b.jpg")
        // Tháng khác không được tính.
        data.checkins["2026-11-30"] = CheckIn(time: date(2026, 11, 30, 23, 0), photoFile: "c.jpg")
        let average = try #require(StreakRules.averageArrival(data, inMonthOf: wed, calendar: calendar))
        #expect(average.hour == 8)
        #expect(average.minute == 50)
    }

    @Test func averageArrivalRoundsToNearestMinute() throws {
        var data = makeData()
        data.checkins["2026-12-07"] = CheckIn(time: date(2026, 12, 7, 9, 0), photoFile: "a.jpg")
        data.checkins["2026-12-08"] = CheckIn(time: date(2026, 12, 8, 9, 1), photoFile: "b.jpg")
        // 9:00.5 → 9:01 (làm tròn lên)
        let average = try #require(StreakRules.averageArrival(data, inMonthOf: wed, calendar: calendar))
        #expect(average.hour == 9)
        #expect(average.minute == 1)
    }

    @Test func averageArrivalNilWhenMonthIsEmpty() {
        var data = makeData()
        data.checkins["2026-11-30"] = CheckIn(time: date(2026, 11, 30, 9, 0), photoFile: "c.jpg")
        #expect(StreakRules.averageArrival(data, inMonthOf: wed, calendar: calendar) == nil)
    }

    // MARK: - DayKey

    @Test func dayKeyRoundTrip() throws {
        let original = date(2026, 12, 9, 15, 30)
        let key = calendar.dayKey(for: original)
        #expect(key == "2026-12-09")
        let restored = try #require(calendar.date(for: key))
        #expect(restored == calendar.startOfDay(for: original))
        #expect(calendar.dayKey(for: restored) == key)
    }

    @Test func dayKeyUsesCalendarTimeZone() {
        // 2026-12-09 20:00 UTC = 03:00 ngày 10 ở GMT+7.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let late = utc.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 20)) ?? .distantPast
        #expect(utc.dayKey(for: late) == "2026-12-09")
        #expect(calendar.dayKey(for: late) == "2026-12-10")
    }

    @Test func dateForInvalidKeyIsNil() {
        #expect(calendar.date(for: "") == nil)
        #expect(calendar.date(for: "hello") == nil)
        #expect(calendar.date(for: "2026-13-01") == nil)
        #expect(calendar.date(for: "2026-02-30") == nil)
    }

    // MARK: - workedMinutes & averageWorkedMinutes

    @Test func workedMinutesNilWithoutCheckOut() {
        let checkIn = CheckIn(time: date(2026, 12, 9, 8, 12), photoFile: "2026-12-09.jpg")
        #expect(StreakRules.workedMinutes(checkIn) == nil)
    }

    @Test func workedMinutesCalculatesElapsedMinutes() {
        let checkIn = CheckIn(
            time: date(2026, 12, 9, 8, 12),
            photoFile: "2026-12-09.jpg",
            checkOut: CheckOut(time: date(2026, 12, 9, 17, 45), photoFile: "2026-12-09-out.jpg")
        )
        #expect(StreakRules.workedMinutes(checkIn) == 9 * 60 + 33)
    }

    @Test func averageWorkedMinutesOnlyCountsDaysWithCheckOutInMonth() {
        var data = makeData()
        // 8h00 (480 phút)
        data.checkins["2026-12-07"] = CheckIn(
            time: date(2026, 12, 7, 9, 0),
            photoFile: "2026-12-07.jpg",
            checkOut: CheckOut(time: date(2026, 12, 7, 17, 0))
        )
        // 9h01 (541 phút) → trung bình 510.5 → làm tròn 511
        data.checkins["2026-12-08"] = CheckIn(
            time: date(2026, 12, 8, 8, 30),
            photoFile: "2026-12-08.jpg",
            checkOut: CheckOut(time: date(2026, 12, 8, 17, 31))
        )
        // Quên ra về → bỏ qua
        data.checkins["2026-12-09"] = CheckIn(
            time: date(2026, 12, 9, 8, 45),
            photoFile: "2026-12-09.jpg"
        )
        // Tháng khác → bỏ qua
        data.checkins["2026-11-30"] = CheckIn(
            time: date(2026, 11, 30, 8, 0),
            photoFile: "2026-11-30.jpg",
            checkOut: CheckOut(time: date(2026, 11, 30, 20, 0))
        )

        #expect(StreakRules.averageWorkedMinutes(data, inMonthOf: wed, calendar: calendar) == 511)
    }

    @Test func averageWorkedMinutesNilWhenNoCheckOutsInMonth() {
        var data = makeData(checkins: ["2026-12-07", "2026-12-08"])
        data.checkins["2026-11-30"] = CheckIn(
            time: date(2026, 11, 30, 9, 0),
            photoFile: "2026-11-30.jpg",
            checkOut: CheckOut(time: date(2026, 11, 30, 18, 0))
        )
        #expect(StreakRules.averageWorkedMinutes(data, inMonthOf: wed, calendar: calendar) == nil)
    }

    @Test func streakUnchangedWhenCheckOutIsMissing() {
        var data = makeData(checkins: ["2026-12-07", "2026-12-08", "2026-12-09"])
        // Chỉ ngày 07 có ra về, ngày 08 và 09 thiếu giờ ra.
        data.checkins["2026-12-07"]?.checkOut = CheckOut(time: date(2026, 12, 7, 18, 0))
        #expect(StreakRules.streak(data, today: wed, calendar: calendar) == 3)
        #expect(StreakRules.bestStreak(data, today: wed, calendar: calendar) == 3)
    }
}
