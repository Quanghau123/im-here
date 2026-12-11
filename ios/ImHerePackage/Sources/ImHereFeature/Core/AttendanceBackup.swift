import CryptoKit
import Foundation
import UniformTypeIdentifiers

public extension UTType {
    static let iminBackup = UTType(exportedAs: "io.github.duong6003.imhere.backup", conformingTo: .data)
}

public struct AttendanceBackupSummary: Equatable, Sendable {
    public let presentDayCount: Int
    public let firstDay: DayKey?
    public let lastDay: DayKey?
    fileprivate let fingerprint: Data
}

public enum AttendanceBackupError: LocalizedError, Equatable, Sendable {
    case notIminBackup
    case unsupportedVersion
    case damagedBackup
    case cannotRead
    case cannotCreate
    case cannotRestore
    case dataChanged
    case backupChanged
    case rollbackFailed

    public var errorDescription: String? {
        switch self {
        case .notIminBackup: "Tệp này không phải bản sao lưu của imin. Hãy chọn tệp .iminbackup do imin tạo."
        case .unsupportedVersion: "Phiên bản bản sao lưu chưa được hỗ trợ. Hãy cập nhật imin rồi thử lại."
        case .damagedBackup: "Bản sao lưu bị hỏng hoặc chưa đầy đủ. Hãy tải lại tệp hoặc chọn bản sao lưu khác."
        case .cannotRead: "Không đọc được bản sao lưu. Hãy tải tệp về thiết bị rồi chọn lại trong Tệp."
        case .cannotCreate: "Không tạo được bản sao lưu. Hãy kiểm tra dung lượng trống rồi thử lại."
        case .cannotRestore: "Không khôi phục được bản sao lưu. Hãy kiểm tra dung lượng trống rồi thử lại."
        case .dataChanged: "Dữ liệu đã thay đổi trong khi xử lý. Hãy thử lại khi đã lưu xong các thay đổi."
        case .backupChanged: "Bản sao lưu đã thay đổi sau khi đọc thử. Hãy chọn lại tệp để kiểm tra trước khi khôi phục."
        case .rollbackFailed: "Không thể đưa ảnh và video cũ về vị trí ban đầu. Tệp cũ vẫn được giữ trên thiết bị. Hãy liên hệ hỗ trợ trước khi thử lại."
        }
    }
}

struct AttendanceBackupPreferences: Codable, Sendable {
    private static let skyKey = "skyMode"
    let skyMode: String
    let companion: String

    init(defaults: UserDefaults?) {
        skyMode = defaults?.string(forKey: Self.skyKey).flatMap(Sky.Mode.init(rawValue:))?.rawValue
            ?? Sky.Mode.auto.rawValue
        companion = defaults?.string(forKey: Companion.storageKey).flatMap(Companion.init(rawValue:))?.rawValue
            ?? Companion.dom.rawValue
    }

    var isValid: Bool {
        Sky.Mode(rawValue: skyMode) != nil && Companion(rawValue: companion) != nil
    }

    func apply(to defaults: UserDefaults?) {
        defaults?.set(skyMode, forKey: Self.skyKey)
        defaults?.set(companion, forKey: Companion.storageKey)
    }
}

actor AttendanceBackupArchive {
    private static let signature = Data("imin-backup\n".utf8)
    private static let version: UInt8 = 1
    private static let chunkSize = 1_048_576
    private static let metadataLimit = 64 * chunkSize

    private struct Media: Codable {
        let name: String
        let size: UInt64
    }

    private struct Manifest: Codable {
        let attendanceSize: UInt64
        let preferences: AttendanceBackupPreferences
        let media: [Media]
    }

    // Signature, version, big-endian manifest size, manifest JSON, attendance.json, media in manifest order, SHA-256.
    func create(
        data: AttendanceData, preferences: AttendanceBackupPreferences, mediaDirectory: URL, day: DayKey
    ) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "imin-backup-\(UUID().uuidString)", directoryHint: .isDirectory)
        let url = directory.appending(path: "imin-\(day).iminbackup", directoryHint: .notDirectory)
        do {
            try Task.checkCancellation()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
            try writeArchive(data: data, preferences: preferences, mediaDirectory: mediaDirectory, to: url)
            return url
        } catch {
            remove(directory)
            if error is CancellationError { throw error }
            throw AttendanceBackupError.cannotCreate
        }
    }

    func inspect(_ url: URL) throws -> AttendanceBackupSummary {
        try readCoordinated(url) { try readArchive($0).summary }
    }

    func stage(
        _ url: URL, matching summary: AttendanceBackupSummary, attendance: URL, media: URL
    ) throws -> (data: AttendanceData, preferences: AttendanceBackupPreferences) {
        do {
            try Task.checkCancellation()
            try FileManager.default.createDirectory(at: media, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(
                at: attendance.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            let archive = try readCoordinated(url) { try readArchive($0, extractingTo: media) }
            guard archive.summary == summary else { throw AttendanceBackupError.backupChanged }
            try archive.attendanceJSON.write(to: attendance, options: .withoutOverwriting)
            return (archive.data, archive.preferences)
        } catch {
            remove(attendance)
            remove(media)
            if error is AttendanceBackupError || error is CancellationError { throw error }
            throw AttendanceBackupError.cannotRestore
        }
    }

    func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }

    private func writeArchive(
        data: AttendanceData, preferences: AttendanceBackupPreferences, mediaDirectory: URL, to url: URL
    ) throws {
        try Self.validate(data)
        let media = try mediaFiles(in: mediaDirectory)
        let encoder = JSONEncoder()
        let attendanceJSON = try encoder.encode(data)
        let manifest = Manifest(attendanceSize: UInt64(attendanceJSON.count), preferences: preferences, media: media)
        let manifestJSON = try encoder.encode(manifest)
        guard attendanceJSON.count <= Self.metadataLimit, manifestJSON.count <= Self.metadataLimit else {
            throw AttendanceBackupError.cannotCreate
        }

        try Data().write(to: url, options: .withoutOverwriting)
        let file = try FileHandle(forWritingTo: url)
        defer { try? file.close() }
        var stream = Stream(file: file)
        try stream.write(Self.signature)
        try stream.write(Data([Self.version]))
        try stream.write(withUnsafeBytes(of: UInt64(manifestJSON.count).bigEndian) { Data($0) })
        try stream.write(manifestJSON)
        try stream.write(attendanceJSON)
        for item in media {
            let input = try FileHandle(forReadingFrom: mediaDirectory.appending(component: item.name))
            defer { try? input.close() }
            try Self.withChunks(size: item.size) { count in
                let bytes = try Self.readExactly(count, from: input)
                try stream.write(bytes)
            }
            guard try input.read(upToCount: 1)?.isEmpty != false else {
                throw AttendanceBackupError.cannotCreate
            }
        }
        try file.write(contentsOf: stream.fingerprint)
        try file.close()
    }

    private func readCoordinated<ResultValue>(
        _ url: URL, read: (URL) throws -> ResultValue
    ) throws -> ResultValue {
        try Task.checkCancellation()
        guard url.startAccessingSecurityScopedResource() else { return try read(url) }
        defer { url.stopAccessingSecurityScopedResource() }

        var coordinationError: NSError?
        var result: Result<ResultValue, Error>?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { file in
            result = Result { try read(file) }
        }
        guard coordinationError == nil, let result else { throw AttendanceBackupError.cannotRead }
        return try result.get()
    }

    private func readArchive(_ url: URL, extractingTo directory: URL? = nil) throws -> (
        data: AttendanceData, attendanceJSON: Data, preferences: AttendanceBackupPreferences, summary: AttendanceBackupSummary
    ) {
        let file: FileHandle
        do {
            file = try FileHandle(forReadingFrom: url)
        } catch {
            throw AttendanceBackupError.cannotRead
        }
        defer { try? file.close() }

        var stream = Stream(file: file)
        let signature = try stream.read(Self.signature.count, exact: false)
        guard signature == Self.signature else {
            throw !signature.isEmpty && Self.signature.starts(with: signature)
                ? AttendanceBackupError.damagedBackup : .notIminBackup
        }
        guard try stream.read(1).first == Self.version else { throw AttendanceBackupError.unsupportedVersion }
        let sizeBytes = try stream.read(MemoryLayout<UInt64>.size)
        let manifestSize = sizeBytes.withUnsafeBytes { UInt64(bigEndian: $0.loadUnaligned(as: UInt64.self)) }
        let manifest: Manifest = try decode(Manifest.self, from: stream.readMetadata(manifestSize))
        guard manifest.preferences.isValid,
              Set(manifest.media.map(\.name)).count == manifest.media.count,
              manifest.media.allSatisfy({ Self.isFilename($0.name) }) else {
            throw AttendanceBackupError.damagedBackup
        }

        let attendanceJSON = try stream.readMetadata(manifest.attendanceSize)
        let data: AttendanceData = try decode(AttendanceData.self, from: attendanceJSON)
        try Self.validate(data)
        for item in manifest.media {
            let output = try directory.map { directory in
                let url = directory.appending(component: item.name, directoryHint: .notDirectory)
                try Data().write(to: url, options: .withoutOverwriting)
                return try FileHandle(forWritingTo: url)
            }
            defer { try? output?.close() }
            try Self.withChunks(size: item.size) { count in
                let bytes = try stream.read(count)
                try output?.write(contentsOf: bytes)
            }
            try output?.close()
        }

        let fingerprint = stream.fingerprint
        guard try stream.read(fingerprint.count) == fingerprint, try stream.read(1, exact: false).isEmpty else {
            throw AttendanceBackupError.damagedBackup
        }
        let keys = data.checkins.keys
        let summary = AttendanceBackupSummary(
            presentDayCount: keys.count, firstDay: keys.min(), lastDay: keys.max(), fingerprint: fingerprint
        )
        return (data, attendanceJSON, manifest.preferences, summary)
    }

    private func decode<Value: Decodable>(_ type: Value.Type, from bytes: Data) throws -> Value {
        do {
            return try JSONDecoder().decode(type, from: bytes)
        } catch {
            throw AttendanceBackupError.damagedBackup
        }
    }

    private func mediaFiles(in directory: URL) throws -> [Media] {
        let fileManager = FileManager.default
        let urls: [URL]
        do {
            urls = try fileManager.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
            )
        } catch let error as CocoaError where [.fileNoSuchFile, .fileReadNoSuchFile].contains(error.code) {
            return []
        }
        return try urls.sorted { $0.lastPathComponent < $1.lastPathComponent }.compactMap { url in
            let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else { return nil }
            guard let size = values.fileSize, size >= 0, Self.isFilename(url.lastPathComponent) else {
                throw AttendanceBackupError.cannotCreate
            }
            return Media(name: url.lastPathComponent, size: UInt64(size))
        }
    }

    private static func validate(_ data: AttendanceData) throws {
        let days = Set(data.checkins.keys).union(data.offDays).union(data.overtimeDays)
        guard days.allSatisfy(isDayKey),
              (0...23).contains(data.workStartHour), (0...23).contains(data.workEndHour),
              (0...59).contains(data.workStartMinute), (0...59).contains(data.workEndMinute),
              (data.photoRetentionDays ?? 0) >= 0
        else { throw AttendanceBackupError.damagedBackup }

        // Photo retention can leave names in JSON after their files are deleted.
        for checkIn in data.checkins.values {
            let names = [
                checkIn.photoFile, checkIn.videoFile, checkIn.secondaryPhotoFile,
                checkIn.checkOut?.photoFile, checkIn.checkOut?.videoFile, checkIn.checkOut?.secondaryPhotoFile,
            ]
            guard names.compactMap({ $0 }).allSatisfy({ $0.isEmpty || isFilename($0) }) else {
                throw AttendanceBackupError.damagedBackup
            }
        }
    }

    private static func isDayKey(_ key: DayKey) -> Bool {
        let parts = key.split(separator: "-", omittingEmptySubsequences: false)
        return parts.count == 3 && parts[0].utf8.count == 4 && parts[1].utf8.count == 2 && parts[2].utf8.count == 2
            && key.utf8.allSatisfy { (48...57).contains($0) || $0 == 45 }
            && (1...13).contains(Int(parts[1]) ?? 0) && (1...31).contains(Int(parts[2]) ?? 0)
    }

    private static func isFilename(_ name: String) -> Bool {
        !name.isEmpty && name != "." && name != ".." && !name.contains("/") && !name.contains("\\") && !name.utf8.contains(0)
    }

    private static func withChunks(size: UInt64, body: (Int) throws -> Void) throws {
        var remaining = size
        while remaining > 0 {
            try Task.checkCancellation()
            let count = Int(min(remaining, UInt64(chunkSize)))
            try autoreleasepool { try body(count) }
            remaining -= UInt64(count)
        }
    }

    private static func readExactly(_ count: Int, from file: FileHandle) throws -> Data {
        var bytes = Data()
        while bytes.count < count {
            guard let next = try file.read(upToCount: count - bytes.count), !next.isEmpty else {
                throw AttendanceBackupError.damagedBackup
            }
            bytes.append(next)
        }
        return bytes
    }

    private struct Stream {
        let file: FileHandle
        private var hash = SHA256()

        init(file: FileHandle) {
            self.file = file
        }

        var fingerprint: Data { Data(hash.finalize()) }

        mutating func write(_ bytes: Data) throws {
            try file.write(contentsOf: bytes)
            hash.update(data: bytes)
        }

        mutating func read(_ count: Int, exact: Bool = true) throws -> Data {
            do {
                let bytes = try exact ? AttendanceBackupArchive.readExactly(count, from: file)
                    : file.read(upToCount: count) ?? Data()
                hash.update(data: bytes)
                return bytes
            } catch let error as AttendanceBackupError {
                throw error
            } catch {
                throw AttendanceBackupError.cannotRead
            }
        }

        mutating func readMetadata(_ size: UInt64) throws -> Data {
            guard size > 0, size <= UInt64(AttendanceBackupArchive.metadataLimit) else {
                throw AttendanceBackupError.damagedBackup
            }
            return try read(Int(size))
        }
    }
}
