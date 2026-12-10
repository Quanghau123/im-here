import AVFoundation
import UIKit

/// Xuất video ngắn không tiếng (.mp4 H.264, tối đa 3 giây) và cắt khung ảnh đại diện ở ~0.5 giây.
enum VideoProcessor {
    static let maxDurationSeconds: Double = 3.0
    static let thumbnailTargetSeconds: Double = 0.5

    static let standardPreset = AVAssetExportPreset1280x720
    static let compactPreset = AVAssetExportPreset640x480

    struct ExportedVideo: Sendable {
        let tempURL: URL
        let thumbnail: UIImage
    }

    /// Xuất lại video thành `.mp4` H.264 không có track âm thanh, cắt tối đa 3 giây,
    /// đồng thời trích ảnh đại diện ở ~0.5s (tự xoay theo `preferredTransform`).
    /// Chạy ngoài main thread; lỗi thì tự dọn file tạm và ném `AttendanceStoreError.videoExportFailed`.
    static func export(sourceURL: URL, compact: Bool) async throws -> ExportedVideo {
        let tempURL = FileManager.default.temporaryDirectory
            .appending(path: "imhere-export-\(UUID().uuidString).mp4", directoryHint: .notDirectory)

        do {
            let asset = AVURLAsset(url: sourceURL)
            let duration = try await asset.load(.duration)
            let durationSeconds = CMTimeGetSeconds(duration)
            guard durationSeconds.isFinite, durationSeconds > 0 else {
                throw AttendanceStoreError.videoExportFailed
            }

            let videoTracks = try await asset.loadTracks(withMediaType: .video)
            guard let sourceVideoTrack = videoTracks.first else {
                throw AttendanceStoreError.videoExportFailed
            }
            let preferredTransform = try await sourceVideoTrack.load(.preferredTransform)

            // Chỉ chèn track hình vào composition → đầu ra tuyệt đối không có track tiếng.
            let clampedSeconds = min(durationSeconds, maxDurationSeconds)
            let timeRange = CMTimeRange(
                start: .zero,
                duration: CMTime(seconds: clampedSeconds, preferredTimescale: 600)
            )
            let composition = AVMutableComposition()
            guard let compositionTrack = composition.addMutableTrack(
                withMediaType: .video,
                preferredTrackID: kCMPersistentTrackID_Invalid
            ) else {
                throw AttendanceStoreError.videoExportFailed
            }
            try compositionTrack.insertTimeRange(timeRange, of: sourceVideoTrack, at: .zero)
            compositionTrack.preferredTransform = preferredTransform

            let preset = compact ? compactPreset : standardPreset
            guard let session = AVAssetExportSession(asset: composition, presetName: preset) else {
                throw AttendanceStoreError.videoExportFailed
            }
            session.shouldOptimizeForNetworkUse = true
            try await session.export(to: tempURL, as: .mp4)

            let thumbnail = try await generateThumbnail(from: tempURL)
            return ExportedVideo(tempURL: tempURL, thumbnail: thumbnail)
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            if error is AttendanceStoreError {
                throw error
            }
            throw AttendanceStoreError.videoExportFailed
        }
    }

    private static func generateThumbnail(from videoURL: URL) async throws -> UIImage {
        let asset = AVURLAsset(url: videoURL)
        let duration = try await asset.load(.duration)
        let seconds = CMTimeGetSeconds(duration)
        let targetSeconds = (seconds.isFinite && seconds > 0.6)
            ? thumbnailTargetSeconds
            : max(0, (seconds.isFinite ? seconds : 0) * 0.5)

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.25, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.25, preferredTimescale: 600)

        let targetTime = CMTime(seconds: targetSeconds, preferredTimescale: 600)
        let cgImage: CGImage
        do {
            cgImage = try await generator.image(at: targetTime).image
        } catch {
            cgImage = try await generator.image(at: .zero).image
        }
        return UIImage(cgImage: cgImage)
    }
}
