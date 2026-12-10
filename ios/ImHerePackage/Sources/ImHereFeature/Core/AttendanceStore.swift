import Foundation
import Observation
import UIKit
import os

public enum AttendanceStoreError: Error, Equatable, Sendable {
    case imageEncodingFailed
    case videoExportFailed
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
    private static let compactPhotoSide: CGFloat = 800
    private static let compactJpegQuality: CGFloat = 0.6
    private static let logger = Logger(subsystem: "io.github.duong6003.imhere", category: "AttendanceStore")

    /// - Parameter rootDirectory: nếu có, JSON (`attendance.json`) và ảnh/video (`checkins/`) nằm dưới thư mục này
    ///   (dùng cho test). Mặc định: JSON ở `Application Support/ImHere/`, ảnh/video ở `Documents/checkins/`.
    public init(rootDirectory: URL? = nil, calendar: Calendar = .current) {
        self.calendar = calendar
        let fileManager = FileManager.default
        if let rootDirectory {
            dataURL = rootDirectory.appending(path: "attendance.json", directoryHint: .notDirectory)
            photosDirectory = rootDirectory.appending(path: "checkins", directoryHint: .isDirectory)
        } else {
            let support = Self.userDirectory(.applicationSupportDirectory, fileManager: fileManager)
            let documents = Self.userDirectory(.documentDirectory, fileManager: fileManager)
            let legacyURL = support
                .appending(path: "ImHere", directoryHint: .isDirectory)
                .appending(path: "attendance.json", directoryHint: .notDirectory)
            dataURL = Self.resolveDataURL(legacy: legacyURL, shared: SharedStorage.dataURL, fileManager: fileManager)
            // Ảnh/video giữ trong Documents của app: widget không cần, khỏi phải chuyển file nặng.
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

    /// Đường dẫn file video vào/ra nếu ngày đó có video và file còn tồn tại trên đĩa.
    public func videoURL(for key: DayKey, kind: PhotoKind) -> URL? {
        let fileName: String? = switch kind {
        case .checkIn: data.checkins[key]?.videoFile
        case .checkOut: data.checkins[key]?.checkOut?.videoFile
        }
        guard let fileName, !fileName.isEmpty else { return nil }
        let url = photosDirectory.appending(path: fileName, directoryHint: .notDirectory)
        return Self.fileExists(url) ? url : nil
    }

    /// Ngày này có ít nhất một clip (vào hoặc ra) còn tồn tại trên đĩa.
    public func hasVideo(for key: DayKey) -> Bool {
        videoURL(for: key, kind: .checkIn) != nil || videoURL(for: key, kind: .checkOut) != nil
    }

    // MARK: - Hành động

    /// Thu ảnh về cạnh dài tối đa 1600px, JPEG 0.8 (ảnh nhẹ: 800px, 0.6), lưu `<key>.jpg`.
    /// Có mặt lại trong ngày thì thay ảnh và giữ giờ đến gốc, giữ nguyên thông tin ra về nếu đã có.
    /// Nếu ngày này trước đó là video thì xoá file video cũ và đặt `videoFile = nil`.
    public func checkIn(photo: UIImage, at time: Date = .now) throws {
        let key = calendar.dayKey(for: time)
        let fileName = Self.photoFileName(for: key)
        let previousVideo = data.checkins[key]?.videoFile
        try writePhoto(photo, fileName: fileName)

        var updated = data
        // Chụp lại chỉ thay ảnh: giữ giờ đến gốc, nếu không giờ vào có thể muộn hơn giờ ra.
        updated.checkins[key] = CheckIn(
            time: data.checkins[key]?.time ?? time,
            photoFile: fileName,
            videoFile: nil,
            checkOut: data.checkins[key]?.checkOut
        )
        try write(updated)
        removeVideoFileIfPresent(previousVideo, fallback: Self.videoFileName(for: key))
        data = updated
        onChange?(data)
    }

    /// Xuất video ngắn không tiếng (tối đa 3 giây, `.mp4` H.264) và lưu ảnh đại diện `<key>.jpg` + video `<key>.mp4`.
    /// Trả về ảnh đại diện để giao diện nạp sẵn cache sau khi lưu thành công.
    @discardableResult
    public func checkIn(video: URL, at time: Date = .now) async throws -> UIImage {
        let prepared = try await prepareVideo(video)
        try commitCheckIn(prepared: prepared, at: time)
        return prepared.thumbnail
    }

    /// Ghi nhận ra về cho ngày của `time`. Cần đã có mặt ngày đó và `time` sau giờ vào.
    /// Nếu có ảnh thì thu cạnh dài 1600px, JPEG 0.8, lưu `<key>-out.jpg`. Gọi lại thì thay ảnh/giờ cũ
    /// và xoá video ra về cũ (nếu có).
    public func checkOut(photo: UIImage?, at time: Date = .now) throws {
        let key = calendar.dayKey(for: time)
        guard var existing = data.checkins[key] else {
            throw AttendanceStoreError.notCheckedIn
        }
        guard time > existing.time else {
            throw AttendanceStoreError.checkOutBeforeCheckIn
        }

        let previousVideo = existing.checkOut?.videoFile
        let fileName: String?
        if let photo {
            let outFile = Self.checkOutPhotoFileName(for: key)
            try writePhoto(photo, fileName: outFile)
            fileName = outFile
        } else {
            fileName = nil
        }

        let newCheckOut = CheckOut(time: time, photoFile: fileName, videoFile: nil)
        if photo == nil, existing.checkOut == newCheckOut { return }

        var updated = data
        existing.checkOut = newCheckOut
        updated.checkins[key] = existing
        try write(updated)
        removeVideoFileIfPresent(previousVideo, fallback: Self.checkOutVideoFileName(for: key))
        data = updated
        onChange?(data)
    }

    /// Ghi nhận ra về bằng video ngắn (không tiếng, tối đa 3 giây). Nếu `video == nil` thì chỉ ghi giờ như `checkOut(photo: nil)`.
    @discardableResult
    public func checkOut(video: URL?, at time: Date = .now) async throws -> UIImage? {
        let key = calendar.dayKey(for: time)
        guard let existing = data.checkins[key] else {
            throw AttendanceStoreError.notCheckedIn
        }
        guard time > existing.time else {
            throw AttendanceStoreError.checkOutBeforeCheckIn
        }

        guard let video else {
            try checkOut(photo: nil, at: time)
            return nil
        }

        let prepared = try await prepareVideo(video)
        try commitCheckOut(prepared: prepared, at: time)
        return prepared.thumbnail
    }

    /// Xuất video ngoài main thread theo cài đặt `compactPhotos` hiện tại.
    func prepareVideo(_ sourceURL: URL) async throws -> VideoProcessor.ExportedVideo {
        let compact = data.compactPhotos
        return try await VideoProcessor.export(sourceURL: sourceURL, compact: compact)
    }

    /// Ghi file video/ảnh đại diện đã xuất xuống đĩa và cập nhật JSON đồng bộ (dùng được trong `withAnimation`).
    func commitCheckIn(prepared: VideoProcessor.ExportedVideo, at time: Date = .now) throws {
        defer { try? FileManager.default.removeItem(at: prepared.tempURL) }
        let key = calendar.dayKey(for: time)
        let photoFile = Self.photoFileName(for: key)
        let videoFile = Self.videoFileName(for: key)
        let hadPriorCheckIn = data.checkins[key] != nil
        let hadPriorVideo = data.checkins[key]?.videoFile != nil

        let videoDest = photosDirectory.appending(path: videoFile, directoryHint: .notDirectory)
        let photoDest = photosDirectory.appending(path: photoFile, directoryHint: .notDirectory)
        do {
            try writePhoto(prepared.thumbnail, fileName: photoFile)
            try moveTempVideo(prepared.tempURL, to: videoDest)

            var updated = data
            updated.checkins[key] = CheckIn(
                time: data.checkins[key]?.time ?? time,
                photoFile: photoFile,
                videoFile: videoFile,
                checkOut: data.checkins[key]?.checkOut
            )
            try write(updated)
            data = updated
            onChange?(data)
        } catch {
            if !hadPriorVideo {
                try? FileManager.default.removeItem(at: videoDest)
            }
            if !hadPriorCheckIn {
                try? FileManager.default.removeItem(at: photoDest)
            }
            throw error
        }
    }

    /// Ghi file video/ảnh đại diện ra về đã xuất xuống đĩa và cập nhật JSON đồng bộ.
    func commitCheckOut(prepared: VideoProcessor.ExportedVideo, at time: Date = .now) throws {
        defer { try? FileManager.default.removeItem(at: prepared.tempURL) }
        let key = calendar.dayKey(for: time)
        guard var existing = data.checkins[key] else {
            throw AttendanceStoreError.notCheckedIn
        }
        guard time > existing.time else {
            throw AttendanceStoreError.checkOutBeforeCheckIn
        }

        let photoFile = Self.checkOutPhotoFileName(for: key)
        let videoFile = Self.checkOutVideoFileName(for: key)
        let hadPriorOutPhoto = existing.checkOut?.photoFile != nil
        let hadPriorOutVideo = existing.checkOut?.videoFile != nil

        let videoDest = photosDirectory.appending(path: videoFile, directoryHint: .notDirectory)
        let photoDest = photosDirectory.appending(path: photoFile, directoryHint: .notDirectory)
        do {
            try writePhoto(prepared.thumbnail, fileName: photoFile)
            try moveTempVideo(prepared.tempURL, to: videoDest)

            var updated = data
            existing.checkOut = CheckOut(time: time, photoFile: photoFile, videoFile: videoFile)
            updated.checkins[key] = existing
            try write(updated)
            data = updated
            onChange?(data)
        } catch {
            if !hadPriorOutVideo {
                try? FileManager.default.removeItem(at: videoDest)
            }
            if !hadPriorOutPhoto {
                try? FileManager.default.removeItem(at: photoDest)
            }
            throw error
        }
    }

    /// Sửa hoặc bổ sung giờ ra về cho một ngày đã có mặt (giữ nguyên ảnh và video ra về nếu đã có).
    public func setCheckOutTime(_ time: Date, for key: DayKey) throws {
        guard var existing = data.checkins[key] else {
            throw AttendanceStoreError.notCheckedIn
        }
        guard time > existing.time else {
            throw AttendanceStoreError.checkOutBeforeCheckIn
        }

        let newCheckOut = CheckOut(
            time: time,
            photoFile: existing.checkOut?.photoFile,
            videoFile: existing.checkOut?.videoFile
        )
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

    /// `nil` = giữ ảnh/video mãi. Chỉ lưu cài đặt; xoá thật bằng `pruneExpiredPhotos`.
    public func setPhotoRetentionDays(_ days: Int?) {
        update { $0.photoRetentionDays = days }
    }

    /// Ảnh nhẹ: cạnh dài 800px, JPEG 0.6; video nhẹ: 640×480. Chỉ áp cho lần chụp/quay sau khi bật.
    public func setCompactPhotos(_ isOn: Bool) {
        update { $0.compactPhotos = isOn }
    }

    // MARK: - Dọn ảnh & video cũ

    /// Các ngày còn file ảnh hoặc video vào/ra trên đĩa và cũ hơn `retentionDays` ngày tính từ đầu ngày `today`.
    public func daysWithExpiredPhotos(retentionDays: Int, today: Date = .now) -> [DayKey] {
        let todayStart = calendar.startOfDay(for: today)
        guard let cutoff = calendar.date(byAdding: .day, value: -retentionDays, to: todayStart) else { return [] }
        return data.checkins.keys.filter { key in
            guard let day = calendar.date(for: key), day < cutoff else { return false }
            return mediaFileURLs(for: key).contains(where: Self.fileExists)
        }
        .sorted()
    }

    /// Xoá file ảnh và video vào/ra của các ngày quá hạn theo `photoRetentionDays`. Giờ vào/ra, ngày nghỉ và streak giữ nguyên.
    /// Trả về các ngày đã xoá để giao diện bỏ ảnh thu nhỏ đang nhớ.
    @discardableResult
    public func pruneExpiredPhotos(today: Date = .now) -> [DayKey] {
        guard let retentionDays = data.photoRetentionDays else { return [] }
        let expired = daysWithExpiredPhotos(retentionDays: retentionDays, today: today)
        var updated = data
        var metadataChanged = false

        for key in expired {
            for url in mediaFileURLs(for: key) where Self.fileExists(url) {
                do {
                    try FileManager.default.removeItem(at: url)
                } catch {
                    Self.logger.error("Không xoá được tệp cũ: \(error.localizedDescription, privacy: .public)")
                }
            }
            if var checkIn = updated.checkins[key] {
                if checkIn.videoFile != nil {
                    checkIn.videoFile = nil
                    metadataChanged = true
                }
                if checkIn.checkOut?.videoFile != nil {
                    checkIn.checkOut?.videoFile = nil
                    metadataChanged = true
                }
                updated.checkins[key] = checkIn
            }
        }

        if metadataChanged {
            data = updated
            do {
                try write(updated)
            } catch {
                Self.logger.error("Không lưu được attendance.json sau khi dọn video cũ: \(error.localizedDescription, privacy: .public)")
            }
            onChange?(data)
        }
        return expired
    }

    private func mediaFileURLs(for key: DayKey) -> [URL] {
        var names = [
            Self.photoFileName(for: key),
            Self.checkOutPhotoFileName(for: key),
            Self.videoFileName(for: key),
            Self.checkOutVideoFileName(for: key),
        ]
        if let customIn = data.checkins[key]?.videoFile, !customIn.isEmpty, !names.contains(customIn) {
            names.append(customIn)
        }
        if let customOut = data.checkins[key]?.checkOut?.videoFile, !customOut.isEmpty, !names.contains(customOut) {
            names.append(customOut)
        }
        return names.map { photosDirectory.appending(path: $0, directoryHint: .notDirectory) }
    }

    private func removeVideoFileIfPresent(_ recordedName: String?, fallback: String) {
        var candidates = [fallback]
        if let recordedName, !recordedName.isEmpty, recordedName != fallback {
            candidates.append(recordedName)
        }
        for name in candidates {
            let url = photosDirectory.appending(path: name, directoryHint: .notDirectory)
            guard Self.fileExists(url) else { continue }
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                Self.logger.error("Không xoá được video cũ: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func moveTempVideo(_ tempURL: URL, to destinationURL: URL) throws {
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
        if Self.fileExists(destinationURL) {
            _ = try fileManager.replaceItemAt(destinationURL, withItemAt: tempURL)
        } else {
            try fileManager.moveItem(at: tempURL, to: destinationURL)
        }
    }

    private static func fileExists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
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

    /// JSON nằm trong App Group để widget đọc được. Lần đầu chép file cũ sang (giữ nguyên bản cũ làm dự phòng);
    /// không có App Group hoặc chép lỗi thì dùng tiếp file cũ để không mất dữ liệu.
    static func resolveDataURL(legacy: URL, shared: URL?, fileManager: FileManager) -> URL {
        guard let shared else { return legacy }
        let sharedExists = fileManager.fileExists(atPath: shared.path(percentEncoded: false))
        guard !sharedExists, fileManager.fileExists(atPath: legacy.path(percentEncoded: false)) else { return shared }
        do {
            try fileManager.createDirectory(at: shared.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fileManager.copyItem(at: legacy, to: shared)
            return shared
        } catch {
            logger.error("Không chép được attendance.json sang App Group: \(error.localizedDescription, privacy: .public)")
            return legacy
        }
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
        let jpeg = try Self.jpegData(from: photo, compact: data.compactPhotos)
        try FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
        try jpeg.write(to: photosDirectory.appending(path: fileName, directoryHint: .notDirectory), options: .atomic)
    }

    private static func photoFileName(for key: DayKey) -> String { "\(key).jpg" }

    private static func checkOutPhotoFileName(for key: DayKey) -> String { "\(key)-out.jpg" }

    private static func videoFileName(for key: DayKey) -> String { "\(key).mp4" }

    private static func checkOutVideoFileName(for key: DayKey) -> String { "\(key)-out.mp4" }

    static func jpegData(from photo: UIImage, compact: Bool = false) throws -> Data {
        // `size` tính bằng point; đổi sang pixel thật rồi thu về cạnh dài tối đa (1600px, hoặc 800px khi ảnh nhẹ).
        let maxSide = compact ? compactPhotoSide : maxPhotoSide
        let quality = compact ? compactJpegQuality : jpegQuality
        let pixelSize = CGSize(width: photo.size.width * photo.scale, height: photo.size.height * photo.scale)
        let longest = max(pixelSize.width, pixelSize.height)
        guard longest > 0 else { throw AttendanceStoreError.imageEncodingFailed }
        let ratio = min(1, maxSide / longest)
        let target = CGSize(
            width: max(1, (pixelSize.width * ratio).rounded()),
            height: max(1, (pixelSize.height * ratio).rounded())
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        let jpeg = renderer.jpegData(withCompressionQuality: quality) { _ in
            photo.draw(in: CGRect(origin: .zero, size: target))
        }
        guard !jpeg.isEmpty else { throw AttendanceStoreError.imageEncodingFailed }
        return jpeg
    }
}
