import Foundation
import Testing
import UIKit
@testable import ImHereFeature

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 7 * 3600) ?? .gmt
    return calendar
}()

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
        ?? .distantPast
}

private func makeImage(width: Int, height: Int) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
    return renderer.image { context in
        UIColor.systemOrange.setFill()
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
}

@MainActor
@Suite("AttendanceStore")
final class AttendanceStoreTests {
    private let wed = date(2026, 12, 9, 8, 37)
    /// Thư mục tạm riêng cho mỗi test (Swift Testing tạo instance mới cho từng @Test), xoá khi xong.
    private let rootURL = FileManager.default.temporaryDirectory
        .appending(path: "ImHereTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    deinit {
        try? FileManager.default.removeItem(at: rootURL)
    }

    private func path(_ name: String) -> String {
        rootURL.appending(path: name).path(percentEncoded: false)
    }

    @Test func startsWithDefaultsWhenNoFile() {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        #expect(store.data == AttendanceData())
        #expect(store.streak(today: wed) == 0)
    }

    @Test func checkInWritesPhotoAndJSON() throws {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        try store.checkIn(photo: makeImage(width: 200, height: 100), at: wed)

        #expect(store.isCheckedIn(on: wed))
        #expect(store.streak(today: wed) == 1)
        let checkIn = try #require(store.data.checkins["2026-12-09"])
        #expect(checkIn.photoFile == "2026-12-09.jpg")
        #expect(checkIn.time == wed)

        let photoURL = store.photoURL(for: "2026-12-09")
        #expect(photoURL.lastPathComponent == "2026-12-09.jpg")
        #expect(FileManager.default.fileExists(atPath: photoURL.path(percentEncoded: false)))
        #expect(UIImage(contentsOfFile: photoURL.path(percentEncoded: false)) != nil)
        #expect(FileManager.default.fileExists(atPath: path("attendance.json")))
    }

    @Test func checkInDownscalesLargePhoto() throws {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        try store.checkIn(photo: makeImage(width: 3200, height: 2000), at: wed)

        let saved = try #require(UIImage(contentsOfFile: store.photoURL(for: "2026-12-09").path(percentEncoded: false)))
        #expect(saved.size.width * saved.scale == 1600)
        #expect(saved.size.height * saved.scale == 1000)
    }

    @Test func checkInKeepsSmallPhotoSize() throws {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        try store.checkIn(photo: makeImage(width: 600, height: 800), at: wed)

        let saved = try #require(UIImage(contentsOfFile: store.photoURL(for: "2026-12-09").path(percentEncoded: false)))
        #expect(saved.size.width * saved.scale == 600)
        #expect(saved.size.height * saved.scale == 800)
    }

    @Test func checkingInAgainSameDayReplacesPhotoKeepsArrivalTime() throws {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        try store.checkIn(photo: makeImage(width: 200, height: 100), at: wed)
        let later = date(2026, 12, 9, 10, 15)
        try store.checkIn(photo: makeImage(width: 400, height: 300), at: later)

        #expect(store.data.checkins.count == 1)
        #expect(store.data.checkins["2026-12-09"]?.time == wed)
        let saved = try #require(UIImage(contentsOfFile: store.photoURL(for: "2026-12-09").path(percentEncoded: false)))
        #expect(saved.size.width * saved.scale == 400)
    }

    @Test func newStoreReadsSavedData() throws {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        try store.checkIn(photo: makeImage(width: 200, height: 100), at: wed)
        store.toggleOff(date(2026, 12, 8))
        store.toggleOvertime(date(2026, 12, 13))
        store.setWorkDays([2, 4])
        store.setWorkStart(hour: 8, minute: 30)
        store.setRemindersOn(false)

        let reloaded = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        #expect(reloaded.data == store.data)
        #expect(reloaded.data.checkins["2026-12-09"]?.time == wed)
        #expect(reloaded.data.offDays == ["2026-12-08"])
        #expect(reloaded.data.overtimeDays == ["2026-12-13"])
        #expect(reloaded.data.workDays == [2, 4])
        #expect(reloaded.data.workStartHour == 8)
        #expect(reloaded.data.workStartMinute == 30)
        #expect(reloaded.data.remindersOn == false)
    }

    @Test func offAndOvertimeExcludeEachOther() {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        let sunday = date(2026, 12, 13)

        store.toggleOvertime(sunday)
        #expect(store.isOvertime(sunday))
        #expect(store.isDue(sunday))

        store.toggleOff(sunday)
        #expect(store.isOff(sunday))
        #expect(!store.isOvertime(sunday))
        #expect(!store.isDue(sunday))

        store.toggleOvertime(sunday)
        #expect(store.isOvertime(sunday))
        #expect(!store.isOff(sunday))

        store.toggleOvertime(sunday)
        #expect(!store.isOvertime(sunday))
        #expect(!store.isOff(sunday))
    }

    @Test func toggleOffTwiceRestores() {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        store.toggleOff(wed)
        #expect(store.isOff(wed))
        store.toggleOff(wed)
        #expect(!store.isOff(wed))
    }

    @Test func corruptJSONIsRenamedAndDefaultsUsed() throws {
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        let garbage = Data("{ không phải json".utf8)
        try garbage.write(to: rootURL.appending(path: "attendance.json"))

        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        #expect(store.data == AttendanceData())
        #expect(!FileManager.default.fileExists(atPath: path("attendance.json")))
        let preserved = try Data(contentsOf: rootURL.appending(path: "attendance.corrupt.json"))
        #expect(preserved == garbage)

        // Vẫn dùng được và ghi lại file mới bình thường.
        store.toggleOff(wed)
        let reloaded = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        #expect(reloaded.isOff(wed))
    }

    @Test func olderFileWithMissingFieldsStillLoads() throws {
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try Data(#"{"offDays":["2026-12-08"]}"#.utf8).write(to: rootURL.appending(path: "attendance.json"))

        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        #expect(store.data.offDays == ["2026-12-08"])
        #expect(store.data.workDays == [2, 3, 4, 5, 6])
        #expect(!FileManager.default.fileExists(atPath: path("attendance.corrupt.json")))
    }

    @Test func onChangeFiresAfterEachChange() throws {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        var received: [AttendanceData] = []
        store.onChange = { received.append($0) }

        store.toggleOff(wed)
        store.setRemindersOn(false)
        store.setRemindersOn(false) // không đổi → không gọi
        try store.checkIn(photo: makeImage(width: 100, height: 100), at: wed)

        #expect(received.count == 3)
        #expect(received.last == store.data)
    }

    @Test func streakAndBestStreakFromStore() throws {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        try store.checkIn(photo: makeImage(width: 50, height: 50), at: date(2026, 12, 7, 9))
        try store.checkIn(photo: makeImage(width: 50, height: 50), at: date(2026, 12, 8, 9))
        #expect(store.streak(today: wed) == 2)
        #expect(store.bestStreak(today: wed) == 2)
        #expect(store.isDue(wed))
    }

    // MARK: - Check-out & JSON cũ

    @Test func legacyJSONWithoutCheckOutOrWorkEndDecodesWithDefaults() throws {
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        let timestamp = wed.timeIntervalSinceReferenceDate
        let legacyJSON = """
        {
          "checkins": {
            "2026-12-09": {
              "photoFile": "2026-12-09.jpg",
              "time": \(timestamp)
            }
          },
          "offDays": ["2026-12-08"],
          "overtimeDays": [],
          "remindersOn": true,
          "workDays": [2, 3, 4, 5, 6],
          "workStartHour": 9,
          "workStartMinute": 0
        }
        """
        try Data(legacyJSON.utf8).write(to: rootURL.appending(path: "attendance.json"))

        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        let checkIn = try #require(store.data.checkins["2026-12-09"])
        #expect(checkIn.photoFile == "2026-12-09.jpg")
        #expect(checkIn.checkOut == nil)
        #expect(store.data.workEndHour == 18)
        #expect(store.data.workEndMinute == 0)
        #expect(store.data.checkoutRemindersOn == false)
        #expect(store.checkOutPhotoURL(for: "2026-12-09") == nil)
        #expect(!FileManager.default.fileExists(atPath: path("attendance.corrupt.json")))
    }

    @Test func checkOutWithoutCheckInThrows() {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        #expect(throws: AttendanceStoreError.notCheckedIn) {
            try store.checkOut(photo: makeImage(width: 200, height: 100), at: date(2026, 12, 9, 17, 45))
        }
        #expect(store.data.checkins.isEmpty)
    }

    @Test func checkOutBeforeOrEqualCheckInThrows() throws {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        try store.checkIn(photo: makeImage(width: 200, height: 100), at: wed)

        #expect(throws: AttendanceStoreError.checkOutBeforeCheckIn) {
            try store.checkOut(photo: makeImage(width: 200, height: 100), at: date(2026, 12, 9, 8, 0))
        }
        #expect(throws: AttendanceStoreError.checkOutBeforeCheckIn) {
            try store.checkOut(photo: nil, at: wed)
        }
        #expect(store.data.checkins["2026-12-09"]?.checkOut == nil)
    }

    @Test func checkOutWithPhotoWritesDownscaledImageAndRetakeReplaces() throws {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        try store.checkIn(photo: makeImage(width: 200, height: 100), at: wed)

        let firstOut = date(2026, 12, 9, 17, 30)
        try store.checkOut(photo: makeImage(width: 3200, height: 2000), at: firstOut)

        let outURL = try #require(store.checkOutPhotoURL(for: "2026-12-09"))
        #expect(outURL.lastPathComponent == "2026-12-09-out.jpg")
        let savedFirst = try #require(UIImage(contentsOfFile: outURL.path(percentEncoded: false)))
        #expect(savedFirst.size.width * savedFirst.scale == 1600)
        #expect(savedFirst.size.height * savedFirst.scale == 1000)
        #expect(store.data.checkins["2026-12-09"]?.checkOut == CheckOut(time: firstOut, photoFile: "2026-12-09-out.jpg"))

        // Chụp lại ra về → thay ảnh và giờ cũ.
        let secondOut = date(2026, 12, 9, 18, 15)
        try store.checkOut(photo: makeImage(width: 500, height: 400), at: secondOut)

        let savedSecond = try #require(UIImage(contentsOfFile: outURL.path(percentEncoded: false)))
        #expect(savedSecond.size.width * savedSecond.scale == 500)
        #expect(savedSecond.size.height * savedSecond.scale == 400)
        #expect(store.data.checkins["2026-12-09"]?.checkOut == CheckOut(time: secondOut, photoFile: "2026-12-09-out.jpg"))
    }

    @Test func retakingCheckInPreservesExistingCheckOut() throws {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        try store.checkIn(photo: makeImage(width: 200, height: 100), at: wed)
        let outTime = date(2026, 12, 9, 17, 45)
        try store.checkOut(photo: makeImage(width: 300, height: 400), at: outTime)

        let laterIn = date(2026, 12, 9, 9, 5)
        try store.checkIn(photo: makeImage(width: 400, height: 300), at: laterIn)

        let checkIn = try #require(store.data.checkins["2026-12-09"])
        #expect(checkIn.time == wed)
        #expect(checkIn.checkOut == CheckOut(time: outTime, photoFile: "2026-12-09-out.jpg"))
    }

    @Test func setCheckOutTimeWithoutPhotoAndPreservingExistingPhoto() throws {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        try store.checkIn(photo: makeImage(width: 200, height: 100), at: wed)

        // Thêm giờ ra không ảnh cho ngày quên.
        let firstOut = date(2026, 12, 9, 17, 30)
        try store.setCheckOutTime(firstOut, for: "2026-12-09")
        #expect(store.data.checkins["2026-12-09"]?.checkOut == CheckOut(time: firstOut, photoFile: nil))
        #expect(store.checkOutPhotoURL(for: "2026-12-09") == nil)

        // Lỗi khi chưa vào hoặc giờ ra trước/bằng giờ vào.
        #expect(throws: AttendanceStoreError.notCheckedIn) {
            try store.setCheckOutTime(date(2026, 12, 8, 17, 0), for: "2026-12-08")
        }
        #expect(throws: AttendanceStoreError.checkOutBeforeCheckIn) {
            try store.setCheckOutTime(date(2026, 12, 9, 8, 37), for: "2026-12-09")
        }

        // Đã có ảnh ra → sửa giờ vẫn giữ nguyên ảnh ra.
        try store.checkOut(photo: makeImage(width: 300, height: 200), at: date(2026, 12, 9, 17, 45))
        let editedOut = date(2026, 12, 9, 18, 20)
        try store.setCheckOutTime(editedOut, for: "2026-12-09")
        #expect(store.data.checkins["2026-12-09"]?.checkOut == CheckOut(time: editedOut, photoFile: "2026-12-09-out.jpg"))
        #expect(store.checkOutPhotoURL(for: "2026-12-09")?.lastPathComponent == "2026-12-09-out.jpg")
    }

    @Test func workEndAndCheckoutSettingsClampPersistAndSkipNoOp() throws {
        let store = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        try store.checkIn(photo: makeImage(width: 100, height: 100), at: wed)
        let outTime = date(2026, 12, 9, 17, 30)
        try store.setCheckOutTime(outTime, for: "2026-12-09")

        var changeCount = 0
        store.onChange = { _ in changeCount += 1 }

        // Không đổi → không gọi onChange.
        try store.setCheckOutTime(outTime, for: "2026-12-09")
        try store.checkOut(photo: nil, at: outTime)
        store.setWorkEnd(hour: 18, minute: 0)
        store.setCheckoutRemindersOn(false)
        #expect(changeCount == 0)

        // Clamp giờ/phút và bật nhắc ra về.
        store.setWorkEnd(hour: 25, minute: -5)
        #expect(store.data.workEndHour == 23)
        #expect(store.data.workEndMinute == 0)
        store.setWorkEnd(hour: -1, minute: 90)
        #expect(store.data.workEndHour == 0)
        #expect(store.data.workEndMinute == 59)
        store.setCheckoutRemindersOn(true)
        #expect(changeCount == 3)

        let reloaded = AttendanceStore(rootDirectory: rootURL, calendar: calendar)
        #expect(reloaded.data == store.data)
        #expect(reloaded.data.workEndHour == 0)
        #expect(reloaded.data.workEndMinute == 59)
        #expect(reloaded.data.checkoutRemindersOn == true)
        #expect(reloaded.data.checkins["2026-12-09"]?.checkOut == CheckOut(time: outTime, photoFile: nil))
    }
}
