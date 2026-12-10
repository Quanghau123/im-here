import Foundation
import Testing
@testable import ImHereFeature

@MainActor
@Suite("Attendance backup")
struct AttendanceBackupTests {
    private let root = FileManager.default.temporaryDirectory
        .appending(path: "AttendanceBackupTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    private let arrival = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test func preparingAnExportPreservesLastBackupDateUntilCompletion() async throws {
        let domain = root.lastPathComponent
        let defaults = try #require(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let store = AttendanceStore(rootDirectory: root, backupDefaults: defaults)

        let url = try await store.createBackup(recordingCompletion: false)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        #expect(store.lastBackupDate == nil)
        #expect(AttendanceStore(rootDirectory: root, backupDefaults: defaults).lastBackupDate == nil)

        store.recordBackupCompletion()
        let completed = try #require(store.lastBackupDate)
        let unsaved = try await store.createBackup(recordingCompletion: false)
        defer { try? FileManager.default.removeItem(at: unsaved.deletingLastPathComponent()) }
        #expect(store.lastBackupDate == completed)
        #expect(AttendanceStore(rootDirectory: root, backupDefaults: defaults).lastBackupDate == completed)
    }

    @Test func roundTripRestoresDataPreferencesAndMediaBytes() async throws {
        let sourceRoot = root.appending(path: "source")
        let destinationRoot = root.appending(path: "destination")
        let sourceDomain = "\(root.lastPathComponent)-source"
        let destinationDomain = "\(root.lastPathComponent)-destination"
        let sourceDefaults = try #require(UserDefaults(suiteName: sourceDomain))
        let destinationDefaults = try #require(UserDefaults(suiteName: destinationDomain))
        defer {
            sourceDefaults.removePersistentDomain(forName: sourceDomain)
            destinationDefaults.removePersistentDomain(forName: destinationDomain)
            try? FileManager.default.removeItem(at: root)
        }
        sourceDefaults.set("night", forKey: "skyMode")
        sourceDefaults.set("cloud", forKey: "companion")

        var data = sampleData()
        data.workDays = [2, 4, 6]
        data.offDays = ["2026-12-08", "2026-12-22"]
        data.alarmRemindersOn = true
        let files = [
            "2026-12-07.jpg": Data([1, 2, 3, 4]),
            "2026-12-07.mp4": Data(repeating: 173, count: 2_100_003),
            "2026-12-07-out.jpg": Data([4, 3, 2, 1]),
            "2026-12-09-out.mp4": Data([3, 5, 7]),
            "unreferenced.jpg": Data([15, 16]),
        ]
        try seed(data, files: files, in: sourceRoot)

        let source = AttendanceStore(rootDirectory: sourceRoot, backupDefaults: sourceDefaults)
        #expect(source.lastBackupDate == nil)
        let url = try await source.createBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let timestamp = try #require(source.lastBackupDate)
        #expect(url.pathExtension == "iminbackup")
        #expect(AttendanceStore(rootDirectory: sourceRoot, backupDefaults: sourceDefaults).lastBackupDate == timestamp)

        let destination = AttendanceStore(rootDirectory: destinationRoot, backupDefaults: destinationDefaults)
        var updates: [AttendanceData] = []
        destination.onChange = { updates.append($0) }
        let summary = try await destination.inspectBackup(at: url)
        #expect(summary.presentDayCount == 2)
        #expect(summary.firstDay == "2026-12-07")
        #expect(summary.lastDay == "2026-12-09")
        #expect(destination.data == AttendanceData())
        #expect(updates.isEmpty)

        try await destination.restoreBackup(from: url, matching: summary)
        #expect(destination.data == data)
        #expect(AttendanceStore(rootDirectory: destinationRoot).data == data)
        #expect(updates == [data])
        #expect(destinationDefaults.string(forKey: "skyMode") == "night")
        #expect(destinationDefaults.string(forKey: "companion") == "cloud")
        #expect(destination.lastBackupDate == nil)
        for (name, contents) in files {
            let restored = try Data(contentsOf: destinationRoot.appending(path: "checkins/\(name)"))
            #expect(restored == contents)
        }
    }

    @Test func damagedArchiveLeavesExistingDataAndMediaUntouched() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let sourceRoot = root.appending(path: "source")
        let destinationRoot = root.appending(path: "destination")
        try seed(sampleData(), files: ["2026-12-07.mp4": Data(repeating: 42, count: 1024)], in: sourceRoot)
        var baseline = AttendanceData()
        baseline.checkins["2026-11-18"] = CheckIn(time: arrival, photoFile: "original.jpg")
        let oldBytes = Data([12, 13, 14])
        try seed(baseline, files: ["original.jpg": oldBytes], in: destinationRoot)
        let source = AttendanceStore(rootDirectory: sourceRoot)
        let destination = AttendanceStore(rootDirectory: destinationRoot)
        let url = try await source.createBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let summary = try await destination.inspectBackup(at: url)

        var archive = try Data(contentsOf: url)
        archive[archive.count - 33] ^= 1
        try archive.write(to: url)

        await #expect(throws: AttendanceBackupError.damagedBackup) {
            _ = try await destination.inspectBackup(at: url)
        }
        await #expect(throws: AttendanceBackupError.damagedBackup) {
            try await destination.restoreBackup(from: url, matching: summary)
        }
        #expect(destination.data == baseline)
        #expect(AttendanceStore(rootDirectory: destinationRoot).data == baseline)
        #expect(try Data(contentsOf: destinationRoot.appending(path: "checkins/original.jpg")) == oldBytes)

        try Data("Khác".utf8).write(to: url)
        await #expect(throws: AttendanceBackupError.notIminBackup) {
            _ = try await destination.inspectBackup(at: url)
        }
    }

    @Test func restoringEmptyBackupReplacesExistingDataAndMedia() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let source = AttendanceStore(rootDirectory: root.appending(path: "empty"))
        let destinationRoot = root.appending(path: "destination")
        try seed(sampleData(), files: ["original.jpg": Data([77])], in: destinationRoot)
        let destination = AttendanceStore(rootDirectory: destinationRoot)
        let url = try await source.createBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let summary = try await destination.inspectBackup(at: url)
        #expect(summary.presentDayCount == 0)
        #expect(summary.firstDay == nil)
        #expect(summary.lastDay == nil)

        try await destination.restoreBackup(from: url, matching: summary)
        #expect(destination.data == AttendanceData())
        #expect(AttendanceStore(rootDirectory: destinationRoot).data == AttendanceData())
        #expect(!FileManager.default.fileExists(atPath: destinationRoot.appending(path: "checkins/original.jpg").path))
    }

    @Test func failedJSONReplacementRollsBackTheMediaSwap() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let sourceRoot = root.appending(path: "source")
        let destinationRoot = root.appending(path: "destination")
        try seed(sampleData(), files: ["new.jpg": Data([1])], in: sourceRoot)
        var baseline = AttendanceData()
        baseline.workStartHour = 8
        let oldBytes = Data([77])
        try seed(baseline, files: ["original.jpg": oldBytes], in: destinationRoot)
        let destination = AttendanceStore(rootDirectory: destinationRoot)
        let url = try await AttendanceStore(rootDirectory: sourceRoot).createBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let summary = try await destination.inspectBackup(at: url)

        let liveJSON = destinationRoot.appending(path: "attendance.json")
        let oldJSON = try Data(contentsOf: liveJSON)
        try FileManager.default.removeItem(at: liveJSON)
        try FileManager.default.createDirectory(at: liveJSON, withIntermediateDirectories: false)
        let marker = liveJSON.appending(path: "original")
        try oldJSON.write(to: marker)

        await #expect(throws: AttendanceBackupError.cannotRestore) {
            try await destination.restoreBackup(from: url, matching: summary)
        }
        #expect(destination.data == baseline)
        #expect(try Data(contentsOf: marker) == oldJSON)
        #expect(try Data(contentsOf: destinationRoot.appending(path: "checkins/original.jpg")) == oldBytes)
        #expect(!FileManager.default.fileExists(atPath: destinationRoot.appending(path: "checkins/new.jpg").path))
    }

    private func sampleData() -> AttendanceData {
        var data = AttendanceData()
        data.checkins = [
            "2026-12-09": CheckIn(
                time: arrival.addingTimeInterval(172_800), photoFile: "2026-12-09.jpg",
                checkOut: CheckOut(time: arrival.addingTimeInterval(201_600), videoFile: "2026-12-09-out.mp4")
            ),
            "2026-12-07": CheckIn(
                time: arrival, photoFile: "2026-12-07.jpg", videoFile: "2026-12-07.mp4",
                checkOut: CheckOut(time: arrival.addingTimeInterval(28_800), photoFile: "2026-12-07-out.jpg")
            ),
        ]
        return data
    }

    private func seed(_ data: AttendanceData, files: [String: Data], in directory: URL) throws {
        let media = directory.appending(path: "checkins", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: media, withIntermediateDirectories: true)
        try JSONEncoder().encode(data).write(to: directory.appending(path: "attendance.json"))
        for (name, bytes) in files {
            try bytes.write(to: media.appending(path: name))
        }
    }
}
