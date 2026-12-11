import CryptoKit
import Foundation
import Testing
@testable import ImHereFeature

@Suite("Camera media backups")
struct CameraBackupTests {
    private let root = FileManager.default.temporaryDirectory.appending(path: "CameraBackup-\(UUID())")
    private let day = "2026-12-09"
    private let signature = Data("imin-backup\n".utf8)

    @Test func roundTripKeepsBothMilestonesAndSecondaryMediaInV1() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appending(path: "source")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        let files = [
            "\(day).jpg": Data([0x31]),
            "\(day)-pip.jpg": Data([0x32]),
            "\(day)-out.jpg": Data([0x33]),
            "\(day)-out-pip.jpg": Data([0x34]),
        ]
        for (name, data) in files { try data.write(to: source.appending(path: name)) }
        let arrival = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var data = AttendanceData()
        data.checkins[day] = CheckIn(
            time: arrival, photoFile: "\(day).jpg",
            checkOut: CheckOut(
                time: arrival.addingTimeInterval(3600), photoFile: "\(day)-out.jpg",
                secondaryPhotoFile: "\(day)-out-pip.jpg", cameraMode: .dual,
                primaryCamera: .front, pipCorner: .topTrailing
            ),
            secondaryPhotoFile: "\(day)-pip.jpg", cameraMode: .dual,
            primaryCamera: .back, pipCorner: .bottomTrailing
        )
        let archive = AttendanceBackupArchive()
        let url = try await archive.create(
            data: data, preferences: AttendanceBackupPreferences(defaults: nil), mediaDirectory: source, day: day
        )
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let bytes = try Data(contentsOf: url)
        #expect(bytes.prefix(signature.count) == signature)
        #expect(bytes[signature.count] == 1)

        let summary = try await archive.inspect(url)
        let restoredMedia = root.appending(path: "media")
        let restored = try await archive.stage(
            url, matching: summary, attendance: root.appending(path: "attendance.json"), media: restoredMedia
        )
        #expect(restored.data == data)
        for (name, bytes) in files {
            #expect(try Data(contentsOf: restoredMedia.appending(path: name)) == bytes)
        }
    }

    @Test func readsLegacyV1AndDefaultsBothCamerasToFront() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let attendance = Data("""
        {"checkins":{"\(day)":{"time":800000000,"photoFile":"\(day).jpg",
        "checkOut":{"time":800003600,"photoFile":"\(day)-out.jpg"}}}}
        """.utf8)
        let foreignBackup = root.appending(path: "legacy.iminbackup")
        try makeArchive(attendance: attendance).write(to: foreignBackup)
        let archive = AttendanceBackupArchive()
        let summary = try await archive.inspect(foreignBackup)
        let restored = try await archive.stage(
            foreignBackup, matching: summary,
            attendance: root.appending(path: "attendance.json"), media: root.appending(path: "media")
        )
        let entry = try #require(restored.data.checkins[day])
        #expect(entry.arrivalTime == Date(timeIntervalSinceReferenceDate: 800_000_000))
        #expect(entry.checkOut?.photoFile == "\(day)-out.jpg")
        for kind in [PhotoKind.checkIn, .checkOut] {
            #expect(entry.secondaryFile(for: kind) == nil)
            #expect(entry.mode(for: kind) == .front)
            #expect(entry.facing(for: kind) == .front)
            #expect(entry.corner(for: kind) == .topLeading)
        }
        #expect(!entry.isBackCameraOnly)
    }

    @Test(arguments: [PhotoKind.checkIn, .checkOut])
    func rejectsPathsInSecondaryPhotoFields(_ kind: PhotoKind) async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let time = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let unsafeName = "../picture.jpg"
        var data = AttendanceData()
        data.checkins[day] = CheckIn(
            time: time, photoFile: "\(day).jpg",
            checkOut: CheckOut(time: time, secondaryPhotoFile: kind == .checkOut ? unsafeName : nil),
            secondaryPhotoFile: kind == .checkIn ? unsafeName : nil
        )
        let url = root.appending(path: "unsafe.iminbackup")
        try makeArchive(attendance: JSONEncoder().encode(data)).write(to: url)
        let archive = AttendanceBackupArchive()
        await #expect(throws: AttendanceBackupError.damagedBackup) { try await archive.inspect(url) }
    }

    private func makeArchive(attendance: Data) -> Data {
        let manifest = Data("""
        {"attendanceSize":\(attendance.count),"preferences":{"skyMode":"auto","companion":"dom"},"media":[]}
        """.utf8)
        var result = signature
        result.append(1)
        result.append(withUnsafeBytes(of: UInt64(manifest.count).bigEndian) { Data($0) })
        result.append(manifest)
        result.append(attendance)
        result.append(Data(SHA256.hash(data: result)))
        return result
    }
}
