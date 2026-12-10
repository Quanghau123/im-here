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

    @Test func rhythmCopyChangesAtTheScheduledEnd() {
        var data = dataWithPriorCheckIn()
        data.workEndMinute = 30
        let before = date(2026, 12, 9, 18, 29)
        let end = date(2026, 12, 9, 18, 30)
        let beforeState = TodayState.make(data: data, now: before, calendar: calendar)
        let endState = TodayState.make(data: data, now: end, calendar: calendar)
        #expect(beforeState.rhythmStatus(data: data, now: before, calendar: calendar) == beforeState.status)
        #expect(endState.rhythmStatus(data: data, now: end, calendar: calendar) == "Đã qua giờ làm, vẫn kịp trước nửa đêm")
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
        #expect(state.status == "Có mặt sớm 48 phút")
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
        #expect(state.status == "Có mặt là được rồi")
        #expect(state.bigDisplay == "9:20")
        #expect(state.displayMode == .arrival)
        #expect(state.action == nil)
    }

    @Test func checkedInOnTime() {
        var data = dataWithPriorCheckIn()
        data.checkins["2026-12-09"] = CheckIn(time: date(2026, 12, 9, 9, 0), photoFile: "2026-12-09.jpg")
        let state = TodayState.make(data: data, now: date(2026, 12, 9, 9, 30), calendar: calendar)
        #expect(state.kind == .checkedIn)
        #expect(state.status == "Có mặt đúng giờ")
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
        #expect(state.status == "Trọn vẹn một ngày")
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
        #expect(state.status == "Trọn vẹn một ngày")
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

    // MARK: - WorkdayRhythmMetrics

    @Test func rhythmMetricsBeforeStartClampsToZero() {
        let data = dataWithPriorCheckIn()
        let now = date(2026, 12, 9, 8, 38)
        let state = TodayState.make(data: data, now: now, calendar: calendar)
        let metrics = WorkdayRhythmMetrics.make(data: data, state: state, todayCheckIn: nil, now: now, calendar: calendar)

        #expect(metrics.showsJourney)
        #expect(metrics.ringProgress == 0)
        #expect(metrics.axisProgress == 0)
        #expect(metrics.leadingAxisLabel == "Vào 9:00")
        #expect(metrics.trailingAxisLabel == "Tan 18:00")
    }

    @Test func rhythmMetricsCheckedInBuildsVoiceOverAndClampsOvertime() {
        var data = AttendanceData()
        // T2 7/12: 9h00 (540p) + T3 8/12: 9h00 (540p) = 18h (1080p)
        data.checkins["2026-12-07"] = CheckIn(
            time: date(2026, 12, 7, 9, 0),
            photoFile: "2026-12-07.jpg",
            checkOut: CheckOut(time: date(2026, 12, 7, 18, 0))
        )
        data.checkins["2026-12-08"] = CheckIn(
            time: date(2026, 12, 8, 9, 0),
            photoFile: "2026-12-08.jpg",
            checkOut: CheckOut(time: date(2026, 12, 8, 18, 0))
        )
        let todayCI = CheckIn(time: date(2026, 12, 9, 8, 12), photoFile: "2026-12-09.jpg")
        data.checkins["2026-12-09"] = todayCI

        // 14:05 → đã làm 5h53 (353p), tuần = 1080 + 353 = 1433p = 23g 53p.
        let now = date(2026, 12, 9, 14, 5)
        let state = TodayState.make(data: data, now: now, calendar: calendar)
        let metrics = WorkdayRhythmMetrics.make(data: data, state: state, todayCheckIn: todayCI, now: now, calendar: calendar)

        #expect(metrics.elapsedMinutes == 353)
        #expect(abs(metrics.ringProgress - (353.0 / 540.0)) < 0.001)
        #expect(abs(metrics.axisProgress - (305.0 / 540.0)) < 0.001)
        #expect(metrics.leadingAxisLabel == "Vào 8:12")
        #expect(metrics.centerAxisLabel == "Tuần 23g 53p")
        #expect(metrics.trailingAxisLabel == "Tan 18:00")
        #expect(
            metrics.accessibilityLabel(state: state, statusText: state.status)
                == "8:12, có mặt sớm 48 phút, đã làm 5 giờ 53 phút, tuần này 23 giờ 53 phút"
        )

        // Tăng ca quá 18:00 (20:30) → kẹp 0…1.
        let overtimeNow = date(2026, 12, 9, 20, 30)
        let overtimeMetrics = WorkdayRhythmMetrics.make(
            data: data,
            state: TodayState.make(data: data, now: overtimeNow, calendar: calendar),
            todayCheckIn: todayCI,
            now: overtimeNow,
            calendar: calendar
        )
        #expect(overtimeMetrics.axisProgress == 1)
        #expect(overtimeMetrics.ringProgress == 1)
    }

    @Test func rhythmMetricsOffAndNotWorkDayHideJourney() {
        var data = dataWithPriorCheckIn()
        data.offDays.insert("2026-12-09")
        let offNow = date(2026, 12, 9, 10, 0)
        let offState = TodayState.make(data: data, now: offNow, calendar: calendar)
        let offMetrics = WorkdayRhythmMetrics.make(data: data, state: offState, todayCheckIn: nil, now: offNow, calendar: calendar)
        #expect(!offMetrics.showsJourney)

        let satNow = date(2026, 12, 12, 10, 0)
        let satState = TodayState.make(data: dataWithPriorCheckIn(), now: satNow, calendar: calendar)
        let satMetrics = WorkdayRhythmMetrics.make(data: dataWithPriorCheckIn(), state: satState, todayCheckIn: nil, now: satNow, calendar: calendar)
        #expect(!satMetrics.showsJourney)
    }

    // MARK: - Đốm & Câu khen / Lời chào chân màn

    @Test func companionMoodSleepsAtNightAndWaitsDuringDaylight() {
        #expect(CompanionMood.forWaiting(sky: .dawn) == .waiting)
        #expect(CompanionMood.forWaiting(sky: .day) == .waiting)
        #expect(CompanionMood.forWaiting(sky: .dusk) == .waiting)
        #expect(CompanionMood.forWaiting(sky: .night) == .sleeping)
    }

    @Test func footerPraiseAndSkyWhisperByState() {
        // Đã vào sớm 48 phút → câu khen ấm
        var earlyData = dataWithPriorCheckIn()
        earlyData.checkins["2026-12-09"] = CheckIn(time: date(2026, 12, 9, 8, 12), photoFile: "2026-12-09.jpg")
        let earlyState = TodayState.make(data: earlyData, now: date(2026, 12, 9, 14, 0), calendar: calendar)
        #expect(TodayFooterCopy.praise(state: earlyState, minutesFromStart: -48) == "Sớm 48 phút, đỉnh quá!")
        #expect(
            TodayFooterCopy.footerLine(state: earlyState, minutesFromStart: -48, sky: .day, bestStreak: 21)
                == "Sớm 48 phút, đỉnh quá! · Kỷ lục 21 ngày"
        )

        // Đã vào đúng giờ
        #expect(TodayFooterCopy.praise(state: earlyState, minutesFromStart: 0) == "Đúng giờ chuẩn chỉnh!")

        // Đi muộn vẫn được khen nhẹ nhàng
        #expect(TodayFooterCopy.praise(state: earlyState, minutesFromStart: 18) == "Có mặt là được rồi")

        // Đã ra về
        var outData = dataWithPriorCheckIn()
        outData.checkins["2026-12-09"] = CheckIn(
            time: date(2026, 12, 9, 8, 12),
            photoFile: "2026-12-09.jpg",
            checkOut: CheckOut(time: date(2026, 12, 9, 17, 45))
        )
        let outState = TodayState.make(data: outData, now: date(2026, 12, 9, 18, 0), calendar: calendar)
        #expect(TodayFooterCopy.praise(state: outState, minutesFromStart: -48) == "Trọn vẹn một ngày, nghỉ ngơi nhé!")

        // Chưa vào (ngày đầu tiên) → dùng lời chào theo khung trời
        let firstState = TodayState.make(data: AttendanceData(), now: date(2026, 12, 9, 8, 30), calendar: calendar)
        #expect(TodayFooterCopy.praise(state: firstState, minutesFromStart: nil) == nil)
        #expect(
            TodayFooterCopy.footerLine(state: firstState, minutesFromStart: nil, sky: .dawn, bestStreak: 0)
                == "Sáng sớm dịu nhẹ"
        )
        #expect(
            TodayFooterCopy.footerLine(state: firstState, minutesFromStart: nil, sky: .day, bestStreak: 10)
                == "Nắng chiều dịu · Kỷ lục 10 ngày"
        )
    }
}
