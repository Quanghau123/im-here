import Foundation
import Testing
@testable import ImHereFeature

/// Lịch cố định: gregorian, GMT+7. 2026-12-09 là Thứ Tư, 2026-12-11 là Thứ Sáu.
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

private func checkIn(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 8, _ minute: Int = 40) -> CheckIn {
    let key = String(format: "%04d-%02d-%02d", year, month, day)
    return CheckIn(time: date(year, month, day, hour, minute), photoFile: "\(key).jpg")
}

@Suite("FilmStripPlan")
struct FilmStripPlanTests {
    @Test func firstDayHasNoPastCardsAndShowsTomorrow() {
        let items = FilmStripPlan.items(data: AttendanceData(), today: date(2026, 12, 9), calendar: calendar)
        #expect(items == [
            .today,
            .next("2026-12-10", label: "Mai"),
        ])
    }

    @Test func fridayNextCardShowsMonday() {
        let items = FilmStripPlan.items(data: AttendanceData(), today: date(2026, 12, 11), calendar: calendar)
        #expect(items.last == .next("2026-12-14", label: "Thứ Hai"))
    }

    @Test func includesPhotoOffMissedAndSkipsNonWorkWithoutCheckIn() {
        var data = AttendanceData()
        // T5 3/12: check-in (earliest)
        // T6 4/12: vắng (ngày làm)
        // T7 5/12: không phải ngày làm, không có mặt → bỏ
        // CN 6/12: không phải ngày làm, có mặt tăng ca → giữ
        // T2 7/12: nghỉ → giữ
        // T3 8/12: có mặt → giữ
        data.checkins["2026-12-03"] = checkIn(2026, 12, 3)
        data.checkins["2026-12-06"] = checkIn(2026, 12, 6)
        data.offDays.insert("2026-12-07")
        data.checkins["2026-12-08"] = checkIn(2026, 12, 8)

        let items = FilmStripPlan.items(data: data, today: date(2026, 12, 9), calendar: calendar)
        #expect(items.count == 7)
        #expect(items[0] == .photo("2026-12-03", checkIn(2026, 12, 3), label: "Thứ Năm 3/12"))
        #expect(items[1] == .missed("2026-12-04", label: "Thứ Sáu 4/12"))
        #expect(items[2] == .photo("2026-12-06", checkIn(2026, 12, 6), label: "Chủ Nhật 6/12"))
        #expect(items[3] == .off("2026-12-07", label: "Thứ Hai 7/12"))
        #expect(items[4] == .photo("2026-12-08", checkIn(2026, 12, 8), label: "Thứ Ba 8/12"))
        #expect(items[5] == .today)
        #expect(items[6] == .next("2026-12-10", label: "Mai"))
    }

    @Test func capsPastItemsAtFourteen() {
        var data = AttendanceData()
        data.workDays = [1, 2, 3, 4, 5, 6, 7]
        let today = date(2026, 12, 25)
        for day in 1...24 {
            let key = String(format: "2026-12-%02d", day)
            data.checkins[key] = checkIn(2026, 12, day)
        }

        let items = FilmStripPlan.items(data: data, today: today, calendar: calendar)
        let pastCount = items.count - 2 // trừ today và next
        #expect(pastCount == 14)
        #expect(items.first?.id == "2026-12-11")
        #expect(items[13].id == "2026-12-24")
        #expect(items[14] == .today)
    }
}
