import Foundation
import Observation
import UIKit
import os

public enum AttendanceStoreError: Error, Equatable, Sendable {
    case imageEncodingFailed
    case notCheckedIn
    case checkOutBeforeCheckIn
}

@MainActor @Observable
public final class AttendanceStore {
    public private(set) var data: AttendanceData

    /// Gọi sau mỗi lần dữ liệu đổi (không gọi lúc khởi tạo).
    @ObservationIgnored
    public var onChange: (@MainActor (AttendanceData) -> Void)?

    public let calendar: Calendar

    @ObservationIgnored private let dataURL: URL
    @ObservationIgnored private let photosDirectory: URL

    private static let maxPhotoSide: CGFloat = 1600
    private static let jpegQuality: CGFloat = 0.8
    private static let logger = Logger(subsystem: "io.github.duong6003.imhere", category: "AttendanceStore")

    /// - Parameter rootDirectory: nếu có, JSON (`attendance.json`) và ảnh (`checkins/`) nằm dưới thư mục này
    ///   (dùng cho test). Mặc định: JSON ở `Application Support/ImHere/`, ảnh ở `Documents/checkins/`.
    public init(rootDirectory: URL? = nil, calendar: Calendar = .current) {
        self.calendar = calendar
        let fileManager = FileManager.default
        if let rootDirectory {
            dataURL = rootDirectory.appending(path: "attendance.json", directoryHint: .notDirectory)
            photosDirectory = rootDirectory.appending(path: "checkins", directoryHint: .isDirectory)
        } else {
            let support = Self.userDirectory(.applicationSupportDirectory, fileManager: fileManager)
            let documents = Self.userDirectory(.documentDirectory, fileManager: fileManager)
            dataURL = support
                .appending(path: "ImHere", directoryHint: .isDirectory)
                .appending(path: "attendance.json", directoryHint: .notDirectory)
            photosDirectory = documents.appending(path: "checkins", directoryHint: .isDirectory)
        }
        data = Self.load(from: dataURL, fileManager: fileManager)
    }

    // MARK: - Truy vấn

    public func streak(today: Date = .now) -> Int {
        StreakRules.streak(data, today: today, calendar: calendar)
    }

    public func bestStreak(today: Date = .now) -> Int {
        StreakRules.bestStreak(data, today: today, calendar: calendar)
    }

    public func isCheckedIn(on day: Date) -> Bool {
        data.checkins[calendar.dayKey(for: day)] != nil
    }

    public func isOff(_ day: Date) -> Bool {
        data.offDays.contains(calendar.dayKey(for: day))
    }

    public func isOvertime(_ day: Date) -> Bool {
        data.overtimeDays.contains(calendar.dayKey(for: day))
    }

    public func isDue(_ day: Date) -> Bool {
        StreakRules.isDue(data, day: day, calendar: calendar)
    }

    public func photoURL(for key: DayKey) -> URL {
        photosDirectory.appending(path: Self.photoFileName(for: key), directoryHint: .notDirectory)
    }

    public func checkOutPhotoURL(for key: DayKey) -> URL? {
        guard let fileName = data.checkins[key]?.checkOut?.photoFile, !fileName.isEmpty else { return nil }
        return photosDirectory.appending(path: fileName, directoryHint: .notDirectory)
    }

    // MARK: - Hành động

    /// Thu ảnh về cạnh dài tối đa 1600px, JPEG 0.8, lưu `<key>.jpg`. Có mặt lại trong ngày thì thay ảnh và giờ,
    /// giữ nguyên thông tin ra về nếu đã có. Nếu ghi JSON lỗi thì dữ liệu trong bộ nhớ được giữ như cũ.
    public func checkIn(photo: UIImage, at time: Date = .now) throws {
        let key = calendar.dayKey(for: time)
        let fileName = Self.photoFileName(for: key)
        try writePhoto(photo, fileName: fileName)

        var updated = data
        // Chụp lại chỉ thay ảnh: giữ giờ đến gốc, nếu không giờ vào có thể muộn hơn giờ ra.
        updated.checkins[key] = CheckIn(
            time: data.checkins[key]?.time ?? time,
            photoFile: fileName,
            checkOut: data.checkins[key]?.checkOut
        )
        try write(updated)
        data = updated
        onChange?(data)
    }

    /// Ghi nhận ra về cho ngày của `time`. Cần đã có mặt ngày đó và `time` sau giờ vào.
    /// Nếu có ảnh thì thu cạnh dài 1600px, JPEG 0.8, lưu `<key>-out.jpg`. Gọi lại thì thay ảnh/giờ cũ.
    public func checkOut(photo: UIImage?, at time: Date = .now) throws {
        let key = calendar.dayKey(for: time)
        guard var existing = data.checkins[key] else {
            throw AttendanceStoreError.notCheckedIn
        }
        guard time > existing.time else {
            throw AttendanceStoreError.checkOutBeforeCheckIn
        }

        let fileName: String?
        if let photo {
            let outFile = Self.checkOutPhotoFileName(for: key)
            try writePhoto(photo, fileName: outFile)
            fileName = outFile
        } else {
            fileName = nil
        }

        let newCheckOut = CheckOut(time: time, photoFile: fileName)
        if photo == nil, existing.checkOut == newCheckOut { return }

        var updated = data
        existing.checkOut = newCheckOut
        updated.checkins[key] = existing
        try write(updated)
        data = updated
        onChange?(data)
    }

    /// Sửa hoặc bổ sung giờ ra về cho một ngày đã có mặt (không thay đổi ảnh ra nếu đã có).
    public func setCheckOutTime(_ time: Date, for key: DayKey) throws {
        guard var existing = data.checkins[key] else {
            throw AttendanceStoreError.notCheckedIn
        }
        guard time > existing.time else {
            throw AttendanceStoreError.checkOutBeforeCheckIn
        }

        let newCheckOut = CheckOut(time: time, photoFile: existing.checkOut?.photoFile)
        guard existing.checkOut != newCheckOut else { return }

        var updated = data
        existing.checkOut = newCheckOut
        updated.checkins[key] = existing
        try write(updated)
        data = updated
        onChange?(data)
    }

    /// Bật/tắt ngày nghỉ. Bật nghỉ thì bỏ tăng ca của ngày đó.
    public func toggleOff(_ day: Date) {
        let key = calendar.dayKey(for: day)
        update { data in
            if data.offDays.remove(key) == nil {
                data.offDays.insert(key)
                data.overtimeDays.remove(key)
            }
        }
    }

    /// Bật/tắt tăng ca. Bật tăng ca thì bỏ ngày nghỉ của ngày đó.
    public func toggleOvertime(_ day: Date) {
        let key = calendar.dayKey(for: day)
        update { data in
            if data.overtimeDays.remove(key) == nil {
                data.overtimeDays.insert(key)
                data.offDays.remove(key)
            }
        }
    }

    public func setWorkDays(_ days: Set<Int>) {
        update { $0.workDays = days }
    }

    /// Giờ được giữ trong 0–23, phút trong 0–59.
    public func setWorkStart(hour: Int, minute: Int) {
        let hour = min(max(hour, 0), 23)
        let minute = min(max(minute, 0), 59)
        update {
            $0.workStartHour = hour
            $0.workStartMinute = minute
        }
    }

    public func setRemindersOn(_ isOn: Bool) {
        update { $0.remindersOn = isOn }
    }

    /// Giờ được giữ trong 0–23, phút trong 0–59.
    public func setWorkEnd(hour: Int, minute: Int) {
        let hour = min(max(hour, 0), 23)
        let minute = min(max(minute, 0), 59)
        update {
            $0.workEndHour = hour
            $0.workEndMinute = minute
        }
    }

    public func setCheckoutRemindersOn(_ isOn: Bool) {
        update { $0.checkoutRemindersOn = isOn }
    }

    // MARK: - Lưu trữ

    /// Áp thay đổi, lưu xuống đĩa (lỗi chỉ được ghi log) và báo `onChange` nếu dữ liệu thật sự đổi.
    private func update(_ change: (inout AttendanceData) -> Void) {
        var updated = data
        change(&updated)
        guard updated != data else { return }
        data = updated
        do {
            try write(updated)
        } catch {
            Self.logger.error("Không lưu được attendance.json: \(error.localizedDescription, privacy: .public)")
        }
        onChange?(data)
    }

    private func write(_ data: AttendanceData) throws {
        try FileManager.default.createDirectory(
            at: dataURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(data).write(to: dataURL, options: .atomic)
    }

    private static func load(from url: URL, fileManager: FileManager) -> AttendanceData {
        guard fileManager.fileExists(atPath: url.path(percentEncoded: false)) else { return AttendanceData() }
        do {
            return try JSONDecoder().decode(AttendanceData.self, from: Data(contentsOf: url))
        } catch {
            logger.error("attendance.json hỏng, đổi tên và dùng dữ liệu mặc định: \(error.localizedDescription, privacy: .public)")
            preserveCorruptFile(at: url, fileManager: fileManager)
            return AttendanceData()
        }
    }

    private static func preserveCorruptFile(at url: URL, fileManager: FileManager) {
        let corruptURL = url.deletingLastPathComponent()
            .appending(path: "attendance.corrupt.json", directoryHint: .notDirectory)
        do {
            if fileManager.fileExists(atPath: corruptURL.path(percentEncoded: false)) {
                try fileManager.removeItem(at: corruptURL)
            }
            try fileManager.moveItem(at: url, to: corruptURL)
        } catch {
            logger.error("Không đổi tên được file hỏng: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func userDirectory(_ directory: FileManager.SearchPathDirectory, fileManager: FileManager) -> URL {
        if let url = fileManager.urls(for: directory, in: .userDomainMask).first { return url }
        return fileManager.temporaryDirectory
    }

    private func writePhoto(_ photo: UIImage, fileName: String) throws {
        let jpeg = try Self.jpegData(from: photo)
        try FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
        try jpeg.write(to: photosDirectory.appending(path: fileName, directoryHint: .notDirectory), options: .atomic)
    }

    private static func photoFileName(for key: DayKey) -> String { "\(key).jpg" }

    private static func checkOutPhotoFileName(for key: DayKey) -> String { "\(key)-out.jpg" }

    private static func jpegData(from photo: UIImage) throws -> Data {
        // `size` tính bằng point; đổi sang pixel thật rồi thu về tối đa 1600px cạnh dài.
        let pixelSize = CGSize(width: photo.size.width * photo.scale, height: photo.size.height * photo.scale)
        let longest = max(pixelSize.width, pixelSize.height)
        guard longest > 0 else { throw AttendanceStoreError.imageEncodingFailed }
        let ratio = min(1, maxPhotoSide / longest)
        let target = CGSize(
            width: max(1, (pixelSize.width * ratio).rounded()),
            height: max(1, (pixelSize.height * ratio).rounded())
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        let jpeg = renderer.jpegData(withCompressionQuality: jpegQuality) { _ in
            photo.draw(in: CGRect(origin: .zero, size: target))
        }
        guard !jpeg.isEmpty else { throw AttendanceStoreError.imageEncodingFailed }
        return jpeg
    }
}
