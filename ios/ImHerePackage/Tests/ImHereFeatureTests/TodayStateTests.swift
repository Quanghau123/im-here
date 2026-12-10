import Foundation
import Testing
@testable import ImHereFeature

/// Lịch cố định: gregorian, GMT+7. 2026-12-09 là Thứ Tư, 2026-12-12 là Thứ Bảy.
private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 7 * 3600) ?? .gmt
    calendar.locale = Locale(identifier: "vi_VN")
    return calendar
}()

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 9, _ minute: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
        ?? .distantPast
}

private func dataWithPriorCheckIn() -> AttendanceData {
    var data = AttendanceData()
    data.checkins["2026-12-08"] = CheckIn(time: date(2026, 12, 8, 8, 45), photoFile: "2026-12-08.jpg")
    return data
}

@Suite("TodayState")
struct TodayStateTests {
    @Test func beforeStart() {
        let state = TodayState.make(data: dataWithPriorCheckIn(), now: date(2026, 12, 9, 8, 12), calendar: calendar)
        #expect(state.kind == .beforeStart)
        #expect(state.status == "Còn 48 phút tới giờ làm")
        #expect(state.bigDisplay == "8:12")
        #expect(state.displayMode == .clock)
        #expect(state.action == .markOff)
        #expect(state.action?.title == "Hôm nay nghỉ")
        #expect(state.canCheckIn)
        #expect(state.canHoldToCheckIn)
        #expect(!state.canHoldToCheckOut)
        #expect(state.canHold)
    }

    @Test func veryLateDoesNotCountHours() {
        let hourLate = TodayState.make(data: dataWithPriorCheckIn(), now: date(2026, 12, 9, 10, 0), calendar: calendar)
        #expect(hourLate.status == "Muộn 1 giờ, vẫn kịp mà")
        let night = TodayState.make(data: dataWithPriorCheckIn(), now: date(2026, 12, 9, 23, 31), calendar: calendar)
        #expect(night.kind == .late)
        #expect(night.status == "Chưa có mặt hôm nay, giữ thẻ là xong")
        #expect(night.bigDisplay == "23:31")
        #expect(night.displayMode == .clock)
    }

    @Test func exactStartTime() {
        let state = TodayState.make(data: dataWithPriorCheckIn(), now: date(2026, 12, 9, 9, 0), calendar: calendar)
        #expect(state.kind == .beforeStart)
        #expect(state.status == "Tới giờ làm rồi")
        #expect(state.action == .markOff)
    }

    @Test func lateAfterStart() {
        let state = TodayState.make(data: dataWithPriorCheckIn(), now: date(2026, 12, 9, 9, 12), calendar: calendar)
        #expect(state.kind == .late)
        #expect(state.status == "Muộn 12 phút, vẫn kịp mà")
        #expect(state.action == .markOff)
        #expect(state.canCheckIn)
    }

    @Test func checkedInEarly() {
        var data = dataWithPriorCheckIn()
        data.checkins["2026-12-09"] = CheckIn(time: date(2026, 12, 9, 8, 12), photoFile: "2026-12-09.jpg")
        let state = TodayState.make(data: data, now: date(2026, 12, 9, 10, 0), calendar: calendar)
        #expect(state.kind == .checkedIn)
        #expect(state.status == "Có mặt lúc 8:12 · sớm 48 phút")
        #expect(state.bigDisplay == "8:12")
        #expect(state.displayMode == .arrival)
        #expect(state.action == nil)
        #expect(!state.canHoldToCheckIn)
        #expect(state.canHoldToCheckOut)
        #expect(state.canHold)
        #expect(!state.isNearWorkEnd)
    }

    @Test func checkedInLateGetsEncouragement() {
        var data = dataWithPriorCheckIn()
        data.checkins["2026-12-09"] = CheckIn(time: date(2026, 12, 9, 9, 20), photoFile: "2026-12-09.jpg")
        let state = TodayState.make(data: data, now: date(2026, 12, 9, 10, 0), calendar: calendar)
        #expect(state.kind == .checkedIn)
        #expect(state.status == "Có mặt lúc 9:20 · có mặt là được rồi")
        #expect(state.bigDisplay == "9:20")
        #expect(state.displayMode == .arrival)
        #expect(state.action == nil)
    }

    @Test func checkedInOnTime() {
        var data = dataWithPriorCheckIn()
        data.checkins["2026-12-09"] = CheckIn(time: date(2026, 12, 9, 9, 0), photoFile: "2026-12-09.jpg")
        let state = TodayState.make(data: data, now: date(2026, 12, 9, 9, 30), calendar: calendar)
        #expect(state.kind == .checkedIn)
        #expect(state.status == "Có mặt lúc 9:00 · đúng giờ")
        #expect(state.bigDisplay == "9:00")
        #expect(state.displayMode == .arrival)
        #expect(state.action == nil)
    }

    @Test func checkedOutShowsWorkedDuration() {
        var data = dataWithPriorCheckIn()
        data.checkins["2026-12-09"] = CheckIn(
            time: date(2026, 12, 9, 8, 12),
            photoFile: "2026-12-09.jpg",
            checkOut: CheckOut(time: date(2026, 12, 9, 17, 45), photoFile: "2026-12-09-out.jpg")
        )
        let state = TodayState.make(data: data, now: date(2026, 12, 9, 18, 10), calendar: calendar)
        #expect(state.kind == .checkedOut)
        #expect(state.status == "Hôm nay làm 9 giờ 33 phút")
        #expect(state.bigDisplay == "9:33")
        #expect(state.displayMode == .worked)
        #expect(state.action == nil)
        #expect(!state.canHold)
        #expect(!state.canHoldToCheckIn)
        #expect(!state.canHoldToCheckOut)
    }

    @Test func checkedOutExactHours() {
        var data = dataWithPriorCheckIn()
        data.checkins["2026-12-09"] = CheckIn(
            time: date(2026, 12, 9, 9, 0),
            photoFile: "2026-12-09.jpg",
            checkOut: CheckOut(time: date(2026, 12, 9, 18, 0))
        )
        let state = TodayState.make(data: data, now: date(2026, 12, 9, 19, 0), calendar: calendar)
        #expect(state.kind == .checkedOut)
        #expect(state.status == "Hôm nay làm 9 giờ")
        #expect(state.bigDisplay == "9:00")
        #expect(state.displayMode == .worked)
    }

    @Test func nearWorkEndWindowStartsSixtyMinutesBeforeWorkEnd() {
        var data = dataWithPriorCheckIn()
        data.workEndHour = 18
        data.workEndMinute = 0
        data.checkins["2026-12-09"] = CheckIn(time: date(2026, 12, 9, 8, 30), photoFile: "2026-12-09.jpg")

        let beforeWindow = TodayState.make(data: data, now: date(2026, 12, 9, 16, 59), calendar: calendar)
        #expect(!beforeWindow.isNearWorkEnd)

        let exactStart = TodayState.make(data: data, now: date(2026, 12, 9, 17, 0), calendar: calendar)
        #expect(exactStart.isNearWorkEnd)

        let afterEnd = TodayState.make(data: data, now: date(2026, 12, 9, 18, 30), calendar: calendar)
        #expect(afterEnd.isNearWorkEnd)
    }

    @Test func markedOffDay() {
        var data = dataWithPriorCheckIn()
        data.offDays.insert("2026-12-09")
        let state = TodayState.make(data: data, now: date(2026, 12, 9, 8, 30), calendar: calendar)
        #expect(state.kind == .off)
        #expect(state.status == "Nghỉ ngơi đi, streak vẫn giữ")
        #expect(state.bigDisplay == "8:30")
        #expect(state.displayMode == .clock)
        #expect(state.action == .cancelOff)
        #expect(state.action?.title == "Huỷ ngày nghỉ")
        #expect(!state.canCheckIn)
        #expect(!state.canHold)
    }

    @Test func notWorkDay() {
        let state = TodayState.make(data: dataWithPriorCheckIn(), now: date(2026, 12, 12, 8, 30), calendar: calendar)
        #expect(state.kind == .notWorkDay)
        #expect(state.status == "Hôm nay được nghỉ")
        #expect(state.bigDisplay == "8:30")
        #expect(state.action == .markOvertime)
        #expect(state.action?.title == "Hôm nay tăng ca")
        #expect(state.canCheckIn)
    }

    @Test func overtimeOnNonWorkDayOffersCancelOvertime() {
        var data = dataWithPriorCheckIn()
        data.overtimeDays.insert("2026-12-12")
        let state = TodayState.make(data: data, now: date(2026, 12, 12, 8, 30), calendar: calendar)
        #expect(state.kind == .beforeStart)
        #expect(state.status == "Còn 30 phút tới giờ làm")
        #expect(state.action == .cancelOvertime)
        #expect(state.action?.title == "Huỷ tăng ca")
    }

    @Test func firstDayEverHidesOffAction() {
        let state = TodayState.make(data: AttendanceData(), now: date(2026, 12, 9, 8, 30), calendar: calendar)
        #expect(state.kind == .firstDay)
        #expect(state.status == "Ngày đầu tiên. Giữ thẻ để bắt đầu")
        #expect(state.bigDisplay == "8:30")
        #expect(state.displayMode == .clock)
        #expect(state.action == nil)
        #expect(state.canCheckIn)
    }

    @Test func arrivalFormatting() {
        #expect(TodayState.arrival(-48) == "sớm 48 phút")
        #expect(TodayState.arrival(-60) == "sớm 1 giờ")
        #expect(TodayState.arrival(-75) == "sớm 1 giờ 15 phút")
        #expect(TodayState.arrival(0) == "đúng giờ")
        #expect(TodayState.arrival(12) == "muộn 12 phút")
        #expect(TodayState.arrival(125) == "muộn 2 giờ 5 phút")
    }
}
