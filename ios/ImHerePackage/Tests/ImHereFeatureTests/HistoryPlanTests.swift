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
        #expect(dec.days[6].kind == .off)                                  // 7/12
        #expect(dec.days[7].kind == .photo(checkIn(2026, 12, 8)))          // 8/12
        #expect(dec.days[8].kind == .today)                                // 9/12
        #expect(dec.days[9].kind == .future)                               // 10/12
        #expect(dec.days[4].kind == .nonWork)                              // 5/12 (T7)

        let nov = months[1]
        #expect(nov.title == "Tháng 11")
        #expect(nov.leadingBlanks == 6) // 1/11/2026 là Chủ Nhật
        #expect(nov.days.count == 30)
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
}
