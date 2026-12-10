import Foundation
import Testing
@testable import ImHereFeature

/// Lịch cố định: gregorian, GMT+7. 2026-12-09 là Thứ Tư (1/12/2026 là Thứ Ba, 1/11/2026 là Chủ Nhật).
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

private func checkIn(_ year: Int, _ month: Int, _ day: Int) -> CheckIn {
    let key = String(format: "%04d-%02d-%02d", year, month, day)
    return CheckIn(time: date(year, month, day, 8, 40), photoFile: "\(key).jpg")
}

@Suite("HistoryPlan")
struct HistoryPlanTests {
    @Test func emptyDataReturnsNoMonths() {
        #expect(HistoryPlan.months(data: AttendanceData(), today: date(2026, 12, 9), calendar: calendar).isEmpty)
    }

    @Test func currentMonthStopsAtEndOfCurrentWeekAndOrdersNewestFirst() throws {
        var data = AttendanceData()
        data.checkins["2026-11-15"] = checkIn(2026, 11, 15)
        data.checkins["2026-12-08"] = checkIn(2026, 12, 8)
        data.offDays.insert("2026-12-07")

        let months = HistoryPlan.months(data: data, today: date(2026, 12, 9), calendar: calendar)
        #expect(months.count == 2)

        let dec = try #require(months.first)
        #expect(dec.title == "Tháng 12")
        #expect(dec.leadingBlanks == 1) // 1/12/2026 là Thứ Ba
        #expect(dec.days.count == 13)   // Hết tuần hiện tại (CN 13/12)
        #expect(dec.presentDays == 1)   // 8/12
        #expect(dec.requiredDays == 5)  // 1, 2, 3, 4, 8/12 (7/12 nghỉ, 9/12 hôm nay chưa vào)
        #expect(dec.days[6].kind == .off)                                  // 7/12
        #expect(dec.days[7].kind == .photo(checkIn(2026, 12, 8)))          // 8/12
        #expect(dec.days[8].kind == .today)                                // 9/12
        #expect(dec.days[9].kind == .future)                               // 10/12
        #expect(dec.days[4].kind == .nonWork)                              // 5/12 (T7)

        let nov = months[1]
        #expect(nov.title == "Tháng 11")
        #expect(nov.leadingBlanks == 6) // 1/11/2026 là Chủ Nhật
        #expect(nov.days.count == 30)
        #expect(nov.presentDays == 0)   // 15/11 là CN, không phải ngày làm nên không đếm
        #expect(nov.requiredDays == 11) // 16–20, 23–27, 30/11 (sau earliest 15/11)
        // Ngày trước check-in đầu tiên (15/11) không bị tính là vắng.
        #expect(nov.days[1].kind == .nonWork)                              // 2/11 (T2, trước earliest)
        #expect(nov.days[15].kind == .missed)                              // 16/11 (T2, sau earliest, vắng)
    }

    @Test func previousYearIncludesYearInTitle() {
        var data = AttendanceData()
        data.checkins["2025-12-20"] = checkIn(2025, 12, 20)
        let months = HistoryPlan.months(data: data, today: date(2026, 1, 5), calendar: calendar)
        #expect(months.map(\.title) == ["Tháng 1", "Tháng 12, 2025"])
    }

    @Test func summaryShowsEarlyBadgeOnlyWhenStrictlyEarlierThanWorkStart() {
        var data = AttendanceData()
        data.workStartHour = 9
        data.workStartMinute = 0
        // Đến TB 8:44 → sớm 16p; làm TB 9:11 (551p).
        data.checkins["2026-12-07"] = CheckIn(
            time: date(2026, 12, 7, 8, 40),
            photoFile: "2026-12-07.jpg",
            checkOut: CheckOut(time: date(2026, 12, 7, 17, 51))
        )
        data.checkins["2026-12-08"] = CheckIn(
            time: date(2026, 12, 8, 8, 48),
            photoFile: "2026-12-08.jpg",
            checkOut: CheckOut(time: date(2026, 12, 8, 17, 59))
        )
        let earlySummary = HistoryPlan.summary(data: data, today: date(2026, 12, 9), calendar: calendar)
        #expect(earlySummary.month == 12)
        #expect(earlySummary.presentDays == 2)
        #expect(earlySummary.requiredDays == 2)
        #expect(earlySummary.averageArrivalText == "8:44")
        #expect(earlySummary.averageWorkedText == "9:11")
        #expect(earlySummary.earlyAverageMinutes == 16)
        #expect(earlySummary.earlyBadgeText == "Sớm TB 16p")

        // Đến muộn TB (9:12) → ẩn badge, không cảnh báo.
        var lateData = AttendanceData()
        lateData.checkins["2026-12-08"] = CheckIn(time: date(2026, 12, 8, 9, 12), photoFile: "2026-12-08.jpg")
        let lateSummary = HistoryPlan.summary(data: lateData, today: date(2026, 12, 9), calendar: calendar)
        #expect(lateSummary.averageArrivalText == "9:12")
        #expect(lateSummary.averageWorkedText == "—")
        #expect(lateSummary.earlyAverageMinutes == nil)
        #expect(lateSummary.earlyBadgeText == nil)

        // Chưa có dữ liệu → "—".
        let emptySummary = HistoryPlan.summary(data: AttendanceData(), today: date(2026, 12, 9), calendar: calendar)
        #expect(emptySummary.presentDays == 0)
        #expect(emptySummary.requiredDays == 0)
        #expect(emptySummary.averageArrivalText == "—")
        #expect(emptySummary.averageWorkedText == "—")
        #expect(emptySummary.earlyBadgeText == nil)
    }

    @Test func completeDaysRequireTwoPhotosOnDueDaysThroughToday() {
        var data = AttendanceData()
        for day in [4, 5, 6, 7, 8, 9, 10, 11] {
            var entry = checkIn(2026, 12, day)
            if day != 9 {
                entry.checkOut = CheckOut(time: date(2026, 12, day, 18), photoFile: day == 8 ? nil : "out.jpg")
            }
            data.checkins[calendar.dayKey(for: date(2026, 12, day))] = entry
        }
        let previousMonth = date(2026, 11, 30)
        data.checkins[calendar.dayKey(for: previousMonth)] = CheckIn(
            time: previousMonth, photoFile: "in.jpg", checkOut: CheckOut(time: previousMonth, photoFile: "out.jpg")
        )
        data.offDays = ["2026-12-07"]
        data.overtimeDays = ["2026-12-05"]
        let summary = HistoryPlan.summary(data: data, today: date(2026, 12, 10, 20), calendar: calendar)
        #expect(summary.presentDays == 5)
        #expect(summary.completeDays == 3)
        #expect(summary.pastHalfDays == [.missingOut: 2])
    }

    @Test func pastHalfDaysExcludeTodayAndOnlyCountDueDaysThisMonth() {
        var data = AttendanceData()
        for day in [4, 5, 6, 7, 8, 9, 10] {
            let entry = checkIn(2026, 12, day)
            data.checkins[calendar.dayKey(for: date(2026, 12, day))] = entry
        }
        data.checkins["2026-11-30"] = checkIn(2026, 11, 30)
        data.checkins["2026-12-04"]?.checkOut = CheckOut(time: date(2026, 12, 4, 18), photoFile: "out.jpg")
        data.checkins["2026-12-08"] = CheckIn(
            time: nil, photoFile: "", checkOut: CheckOut(time: date(2026, 12, 8, 18), photoFile: "out.jpg")
        )
        data.offDays = ["2026-12-07"]
        data.overtimeDays = ["2026-12-05"]

        let summary = HistoryPlan.summary(data: data, today: date(2026, 12, 9, 12), calendar: calendar)
        #expect(summary.completeDays == 1)
        #expect(summary.pastHalfDays == [.missingOut: 1, .missingIn: 1]) // Tăng ca 5/12 và ngày làm 8/12.
    }

    @Test func fullMonthStampRequiresPastMonthCompleteAndAtLeastFourLeadingBlanks() throws {
        // Tháng 11/2026 có 1/11 là CN (leadingBlanks == 6) và 21 ngày làm việc (T2–T6).
        var fullNov = AttendanceData()
        for day in 1...30 {
            let d = date(2026, 11, day)
            if fullNov.workDays.contains(calendar.component(.weekday, from: d)) {
                fullNov.checkins[calendar.dayKey(for: d)] = checkIn(2026, 11, day)
            }
        }
        // Xét từ tháng 12/2026: Tháng 11 đã qua, trọn 21/21, trống 6 ô → hiện tem.
        let decMonths = HistoryPlan.months(data: fullNov, today: date(2026, 12, 10), calendar: calendar)
        let novFromDec = try #require(decMonths.first(where: { $0.month == 11 }))
        #expect(novFromDec.leadingBlanks == 6)
        #expect(novFromDec.presentDays == 21)
        #expect(novFromDec.requiredDays == 21)
        #expect(!novFromDec.isCurrentMonth)
        #expect(novFromDec.showsFullMonthStamp)

        // Đang ở giữa tháng 11 (tháng hiện tại) → KHÔNG hiện tem dù đã đủ tới hôm nay.
        let midNovMonths = HistoryPlan.months(data: fullNov, today: date(2026, 11, 13), calendar: calendar)
        let novCurrent = try #require(midNovMonths.first(where: { $0.month == 11 }))
        #expect(novCurrent.isCurrentMonth)
        #expect(!novCurrent.showsFullMonthStamp)

        // Thiếu 1 ngày trong tháng 11 → KHÔNG hiện tem.
        var partialNov = fullNov
        partialNov.checkins.removeValue(forKey: "2026-11-10")
        let partialMonths = HistoryPlan.months(data: partialNov, today: date(2026, 12, 10), calendar: calendar)
        let novPartial = try #require(partialMonths.first(where: { $0.month == 11 }))
        #expect(novPartial.presentDays == 20)
        #expect(!novPartial.showsFullMonthStamp)

        // Tháng đã qua, trọn 100%, nhưng leadingBlanks < 4 (Tháng 12/2026 có 1/12 là Thứ Ba → leadingBlanks == 1) → KHÔNG hiện tem.
        var fullDec = AttendanceData()
        for day in 1...31 {
            let d = date(2026, 12, day)
            if fullDec.workDays.contains(calendar.component(.weekday, from: d)) {
                fullDec.checkins[calendar.dayKey(for: d)] = checkIn(2026, 12, day)
            }
        }
        let janMonths = HistoryPlan.months(data: fullDec, today: date(2027, 1, 5), calendar: calendar)
        let decPast = try #require(janMonths.first(where: { $0.year == 2026 && $0.month == 12 }))
        #expect(decPast.leadingBlanks == 1)
        #expect(decPast.presentDays == decPast.requiredDays && decPast.requiredDays > 0)
        #expect(!decPast.showsFullMonthStamp)
    }
}
