#if DEBUG
import AVFoundation
import CoreGraphics
import CoreMedia
import Foundation
import UIKit

/// Sinh clip video giả bằng `AVAssetWriter` (gradient chuyển màu + bóng người cách điệu, không dùng ảnh bản quyền).
/// Dùng cho chế độ `-demoVideo YES` trên simulator và unit test `AttendanceStore`.
enum SimulatorVideo {
    struct Palette: Sendable {
        let top: (CGFloat, CGFloat, CGFloat)
        let mid: (CGFloat, CGFloat, CGFloat)
        let bottom: (CGFloat, CGFloat, CGFloat)
        let silhouette: (CGFloat, CGFloat, CGFloat)
    }

    static let warmMorning = Palette(
        top: (0xF2, 0x6B, 0x33),
        mid: (0xE9, 0x6F, 0x7E),
        bottom: (0x5B, 0x4B, 0x9E),
        silhouette: (1.0, 0.93, 0.84)
    )

    static let goldenDay = Palette(
        top: (0xF5, 0x9E, 0x3B),
        mid: (0xEA, 0x6A, 0x68),
        bottom: (0x7D, 0x52, 0x99),
        silhouette: (1.0, 0.95, 0.86)
    )

    static let eveningIndigo = Palette(
        top: (0x2E, 0x34, 0x78),
        mid: (0x52, 0x3E, 0x8C),
        bottom: (0x1B, 0x20, 0x4A),
        silhouette: (0.88, 0.86, 0.98)
    )

    enum GeneratorError: Error {
        case cannotAddInput
        case cannotStartWriting
        case pixelBufferFailed
        case writingFailed
    }

    /// Ghi một clip video `.mp4` hoặc `.mov` (theo đuôi của `url`) dài `durationSeconds` giây.
    /// Có thể thêm track âm thanh AAC (`includeAudio: true`) để unit test kiểm tra bước bỏ tiếng.
    static func makeClip(
        to url: URL,
        durationSeconds: Double = VideoProcessor.maxDurationSeconds,
        size: CGSize = CGSize(width: 540, height: 720),
        fps: Int32 = 24,
        palette: Palette = warmMorning,
        includeAudio: Bool = false,
        stillImage: CGImage? = nil
    ) async throws {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: url.path(percentEncoded: false)) {
            try fileManager.removeItem(at: url)
        }
        try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)

        let width = max(16, Int(size.width) & ~1)
        let height = max(16, Int(size.height) & ~1)
        let fileType: AVFileType = url.pathExtension.lowercased() == "mov" ? .mov : .mp4

        let writer = try AVAssetWriter(outputURL: url, fileType: fileType)
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ]
        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoInput.expectsMediaDataInRealTime = false

        let bufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: videoInput,
            sourcePixelBufferAttributes: bufferAttributes
        )
        guard writer.canAdd(videoInput) else { throw GeneratorError.cannotAddInput }
        writer.add(videoInput)

        var audioInput: AVAssetWriterInput?
        if includeAudio {
            let audioSettings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100.0,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 64_000,
            ]
            let input = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
            input.expectsMediaDataInRealTime = false
            guard writer.canAdd(input) else { throw GeneratorError.cannotAddInput }
            writer.add(input)
            audioInput = input
        }

        guard writer.startWriting() else { throw GeneratorError.cannotStartWriting }
        writer.startSession(atSourceTime: .zero)

        let totalFrames = max(2, Int((durationSeconds * Double(fps)).rounded()))
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let sampleRate = 44_100
        let samplesPerFrame = sampleRate / Int(fps)
        var audioSampleOffset: Int64 = 0

        for frame in 0..<totalFrames {
            try Task.checkCancellation()
            while !videoInput.isReadyForMoreMediaData {
                try await Task.sleep(for: .milliseconds(4))
            }

            guard let pool = adaptor.pixelBufferPool else { throw GeneratorError.pixelBufferFailed }
            var bufferOut: CVPixelBuffer?
            let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &bufferOut)
            guard status == kCVReturnSuccess, let pixelBuffer = bufferOut else {
                throw GeneratorError.pixelBufferFailed
            }

            let phase = Double(frame) / Double(totalFrames)
            drawFrame(
                into: pixelBuffer,
                width: width,
                height: height,
                phase: phase,
                palette: palette,
                colorSpace: colorSpace,
                stillImage: stillImage
            )

            let presentationTime = CMTime(value: CMTimeValue(frame), timescale: fps)
            guard adaptor.append(pixelBuffer, withPresentationTime: presentationTime) else {
                throw GeneratorError.writingFailed
            }

            if let audioInput {
                while !audioInput.isReadyForMoreMediaData {
                    try await Task.sleep(for: .milliseconds(4))
                }
                if let sampleBuffer = makeAudioSampleBuffer(
                    sampleOffset: audioSampleOffset,
                    sampleCount: samplesPerFrame,
                    sampleRate: sampleRate
                ) {
                    audioInput.append(sampleBuffer)
                    audioSampleOffset += Int64(samplesPerFrame)
                }
            }
        }

        videoInput.markAsFinished()
        audioInput?.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else {
            throw writer.error ?? GeneratorError.writingFailed
        }
    }

    private static func drawFrame(
        into pixelBuffer: CVPixelBuffer,
        width: Int,
        height: Int,
        phase: Double,
        palette: Palette,
        colorSpace: CGColorSpace,
        stillImage: CGImage?
    ) {
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else { return }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let cg = CGContext(
            data: baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else { return }

        if let stillImage {
            let scale = max(CGFloat(width) / CGFloat(stillImage.width), CGFloat(height) / CGFloat(stillImage.height))
            let drawnWidth = CGFloat(stillImage.width) * scale
            let drawnHeight = CGFloat(stillImage.height) * scale
            cg.draw(stillImage, in: CGRect(
                x: (CGFloat(width) - drawnWidth) / 2, y: (CGFloat(height) - drawnHeight) / 2,
                width: drawnWidth, height: drawnHeight
            ))
            return
        }

        // Lật trục Y để hệ toạ độ khớp với UIKit (gốc trên-trái).
        cg.translateBy(x: 0, y: CGFloat(height))
        cg.scaleBy(x: 1, y: -1)

        let w = CGFloat(width)
        let h = CGFloat(height)
        let wave = CGFloat(sin(phase * 2 * .pi))
        let cosWave = CGFloat(cos(phase * 2 * .pi))

        // Gradient chuyển màu mượt qua một vòng trong suốt clip.
        let topColor = shiftedColor(palette.top, shift: wave * 18)
        let midColor = shiftedColor(palette.mid, shift: cosWave * 16)
        let bottomColor = shiftedColor(palette.bottom, shift: -wave * 14)

        cg.setFillColor(topColor)
        cg.fill(CGRect(x: 0, y: 0, width: w, height: h))

        if let gradient = CGGradient(
            colorsSpace: colorSpace,
            colors: [topColor, midColor, bottomColor] as CFArray,
            locations: [0, 0.52 + wave * 0.08, 1]
        ) {
            cg.drawLinearGradient(
                gradient,
                start: CGPoint(x: w * (0.25 + wave * 0.25), y: 0),
                end: CGPoint(x: w * (0.75 - wave * 0.25), y: h),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }

        // Vầng sáng mềm trôi nhẹ phía sau bóng người.
        let glowCenter = CGPoint(x: w * (0.5 + wave * 0.14), y: h * (0.34 + cosWave * 0.04))
        let glowColors = [
            CGColor(colorSpace: colorSpace, components: [1, 0.96, 0.88, 0.34]) ?? topColor,
            CGColor(colorSpace: colorSpace, components: [1, 0.96, 0.88, 0.0]) ?? bottomColor,
        ] as CFArray
        if let radial = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0, 1]) {
            cg.drawRadialGradient(
                radial,
                startCenter: glowCenter,
                startRadius: 0,
                endCenter: glowCenter,
                endRadius: w * 0.45,
                options: []
            )
        }

        // Bóng đầu + vai đồng bộ với `SimulatorSelfie`, nghiêng/nhún rất nhẹ theo vòng lặp.
        let sil = palette.silhouette
        cg.setFillColor(red: sil.0, green: sil.1, blue: sil.2, alpha: 1)
        let swayX = wave * w * 0.025
        let bobY = cosWave * h * 0.012
        let headRadius = w * 0.19
        let headCenter = CGPoint(x: w / 2 + swayX, y: h * 0.36 + bobY)
        cg.fillEllipse(in: CGRect(
            x: headCenter.x - headRadius,
            y: headCenter.y - headRadius,
            width: headRadius * 2,
            height: headRadius * 2
        ))

        let shoulderWidth = w * 0.74
        let shoulderHeight = h * 0.62
        let shoulderRect = CGRect(
            x: w / 2 + swayX * 0.6 - shoulderWidth / 2,
            y: h * 0.53 + bobY * 0.6,
            width: shoulderWidth,
            height: shoulderHeight
        )
        let shoulderPath = CGPath(
            roundedRect: shoulderRect,
            cornerWidth: shoulderWidth / 2,
            cornerHeight: shoulderWidth / 2,
            transform: nil
        )
        cg.addPath(shoulderPath)
        cg.fillPath()
    }

    private static func shiftedColor(_ rgb: (CGFloat, CGFloat, CGFloat), shift: CGFloat) -> CGColor {
        let r = min(255, max(0, rgb.0 + shift)) / 255
        let g = min(255, max(0, rgb.1 + shift * 0.6)) / 255
        let b = min(255, max(0, rgb.2 - shift * 0.5)) / 255
        return UIColor(red: r, green: g, blue: b, alpha: 1).cgColor
    }

    private static func makeAudioSampleBuffer(
        sampleOffset: Int64,
        sampleCount: Int,
        sampleRate: Int
    ) -> CMSampleBuffer? {
        var asbd = AudioStreamBasicDescription(
            mSampleRate: Float64(sampleRate),
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
            mBytesPerPacket: 2,
            mFramesPerPacket: 1,
            mBytesPerFrame: 2,
            mChannelsPerFrame: 1,
            mBitsPerChannel: 16,
            mReserved: 0
        )

        var formatDesc: CMAudioFormatDescription?
        guard CMAudioFormatDescriptionCreate(
            allocator: kCFAllocatorDefault,
            asbd: &asbd,
            layoutSize: 0,
            layout: nil,
            magicCookieSize: 0,
            magicCookie: nil,
            extensions: nil,
            formatDescriptionOut: &formatDesc
        ) == noErr, let formatDesc else { return nil }

        var samples = [Int16](repeating: 0, count: sampleCount)
        let frequency = 440.0
        for i in 0..<sampleCount {
            let t = Double(sampleOffset + Int64(i)) / Double(sampleRate)
            samples[i] = Int16(sin(2 * .pi * frequency * t) * 4000.0)
        }

        let byteCount = sampleCount * MemoryLayout<Int16>.size
        var blockBuffer: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault,
            memoryBlock: nil,
            blockLength: byteCount,
            blockAllocator: kCFAllocatorDefault,
            customBlockSource: nil,
            offsetToData: 0,
            dataLength: byteCount,
            flags: 0,
            blockBufferOut: &blockBuffer
        ) == kCMBlockBufferNoErr, let blockBuffer else { return nil }

        let replaceStatus = samples.withUnsafeBytes { rawBuffer -> OSStatus in
            guard let ptr = rawBuffer.baseAddress else { return -1 }
            return CMBlockBufferReplaceDataBytes(
                with: ptr,
                blockBuffer: blockBuffer,
                offsetIntoDestination: 0,
                dataLength: byteCount
            )
        }
        guard replaceStatus == kCMBlockBufferNoErr else { return nil }

        var sampleBuffer: CMSampleBuffer?
        let pts = CMTime(value: sampleOffset, timescale: CMTimeScale(sampleRate))
        guard CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: kCFAllocatorDefault,
            dataBuffer: blockBuffer,
            formatDescription: formatDesc,
            sampleCount: sampleCount,
            presentationTimeStamp: pts,
            packetDescriptions: nil,
            sampleBufferOut: &sampleBuffer
        ) == noErr else { return nil }

        return sampleBuffer
    }
}
#endif
