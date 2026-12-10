import Foundation
import Testing
@testable import ImHereFeature

struct SettingsTextTests {
    @Test func reminderSummaryIncludesBothTimesAndOneRepeatCount() {
        var data = AttendanceData()
        data.workStartMinute = 5
        data.workEndMinute = 30
        data.remindersOn = true
        data.checkoutRemindersOn = true
        data.alarmRemindersOn = true
        data.reminderRepeats = 3

        let summary = SettingsText.reminderSummary(for: data)
        #expect(summary.display == "9:05 · 18:30 · nhắc lại 3 lần")
        #expect(summary.spoken == "Vào làm lúc 9:05, Tan làm lúc 18:30, nhắc lại 3 lần")
    }

    @Test func checkInSummaryUsesOnlyEnabledOptions() {
        var data = AttendanceData()
        data.remindersOn = true
        data.checkoutRemindersOn = false
        data.alarmRemindersOn = false
        data.reminderRepeats = 0
        #expect(SettingsText.reminderSummary(for: data).display == "9:00")

        data.alarmRemindersOn = true
        #expect(SettingsText.reminderSummary(for: data).display == "9:00")

        data.reminderRepeats = 3
        let summary = SettingsText.reminderSummary(for: data)
        #expect(summary.display == "9:00 · nhắc lại 3 lần")
        #expect(summary.spoken == "Vào làm lúc 9:00, nhắc lại 3 lần")

        data.alarmRemindersOn = false
        data.reminderRepeats = 1
        #expect(SettingsText.reminderSummary(for: data).display == "9:00 · nhắc lại 1 lần")
    }

    @Test func checkoutOnlySummaryIncludesRepeatCountAndBothOffShowsOff() {
        var data = AttendanceData()
        data.remindersOn = false
        data.checkoutRemindersOn = false
        data.alarmRemindersOn = true
        data.reminderRepeats = 2
        #expect(SettingsText.reminderSummary(for: data).display == "Tắt")
        #expect(SettingsText.reminderSummary(for: data).spoken == "Tắt")

        data.checkoutRemindersOn = true
        let summary = SettingsText.reminderSummary(for: data)
        #expect(summary.display == "18:00 · nhắc lại 2 lần")
        #expect(summary.spoken == "Tan làm lúc 18:00, nhắc lại 2 lần")

        data.reminderRepeats = 0
        #expect(SettingsText.reminderSummary(for: data).display == "18:00")
    }

    @Test func lastBackupUsesLocalCalendarDaysAndExactBoundaries() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Ho_Chi_Minh"))
        let midnight = try #require(calendar.date(for: "2026-12-10"))
        let now = midnight.addingTimeInterval(20)

        #expect(SettingsText.lastBackup(nil, now: now, calendar: calendar) == "Chưa sao lưu lần nào")
        #expect(SettingsText.lastBackup(now - 59, now: now, calendar: calendar) == "Vừa xong")
        #expect(SettingsText.lastBackup(now - 60, now: now, calendar: calendar) == "Hôm qua")
        #expect(SettingsText.lastBackup(midnight, now: midnight + 60, calendar: calendar) == "Hôm nay")
        let twelveDaysAgo = try #require(calendar.date(for: "2026-11-28"))
        #expect(SettingsText.lastBackup(twelveDaysAgo, now: now, calendar: calendar) == "12 ngày trước")
        let day364 = try #require(calendar.date(for: "2025-12-11"))
        #expect(SettingsText.lastBackup(day364, now: now, calendar: calendar) == "364 ngày trước")
        let day365 = try #require(calendar.date(for: "2025-12-10"))
        #expect(SettingsText.lastBackup(day365, now: now, calendar: calendar) == "10/12/2025")
    }

    @Test func restoreCopyCoversDateRangesAndSettingsOnly() {
        let warning = "Toàn bộ dữ liệu hiện tại trên máy sẽ bị thay thế và không thể hoàn tác."
        #expect(SettingsText.restoreConfirmation(count: 48, firstDay: "2026-10-12", lastDay: "2026-12-10")
            == "Bản sao lưu gồm 48 ngày có mặt, từ 12/10/2026 đến 10/12/2026. \(warning)")
        #expect(SettingsText.restoreConfirmation(count: 1, firstDay: "2026-12-10", lastDay: "2026-12-10")
            == "Bản sao lưu gồm 1 ngày có mặt, từ 10/12/2026 đến 10/12/2026. \(warning)")
        #expect(SettingsText.restoreConfirmation(count: 0, firstDay: nil, lastDay: nil)
            == "Bản sao lưu này chưa có ngày có mặt nào, chỉ gồm cài đặt. \(warning)")
        #expect(SettingsText.restoreSuccess(count: 0) == "Đã khôi phục toàn bộ cài đặt từ bản sao lưu.")
        #expect(SettingsText.restoreSuccess(count: 48)
            == "Đã khôi phục 48 ngày có mặt cùng toàn bộ ảnh, video và cài đặt của bạn.")
    }
}
