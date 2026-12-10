import Foundation

struct SelfieCaptureState: Equatable, Sendable {
    enum Media: Equatable, Sendable { case photo, video }
    enum Unavailability: Equatable, Sendable { case restricted, missingCamera, sessionFailed }
    private enum SessionRecovery { case available, restarting, used }

    enum Phase: Equatable, Sendable {
        case idle
        case recording(Recording)
        case review(Media)
        case denied
        case unavailable(Unavailability)
    }

    struct Recording: Equatable, Sendable {
        let startedAt: Duration
        let handsFree: Bool
        var stoppedAt: Duration?

        func elapsed(at now: Duration, limit: Duration) -> Duration {
            min(limit, max(.zero, (stoppedAt ?? now) - startedAt))
        }

        func progress(at now: Duration, limit: Duration) -> Double {
            elapsed(at: now, limit: limit) / limit
        }
    }

    static let shutterHold = 0.22
    static let minimumVideo = Duration.milliseconds(400)

    private(set) var phase: Phase = .idle
    private var sessionRecovery: SessionRecovery = .available

    var recording: Recording? {
        if case let .recording(recording) = phase { recording } else { nil }
    }

    var isReview: Bool {
        if case .review = phase { true } else { false }
    }

    mutating func beginRecording(at now: Duration, handsFree: Bool) -> Bool {
        guard phase == .idle else { return false }
        phase = .recording(Recording(startedAt: now, handsFree: handsFree))
        return true
    }

    mutating func endRecording(at now: Duration) -> Bool {
        guard var recording, recording.stoppedAt == nil else { return false }
        recording.stoppedAt = now
        phase = .recording(recording)
        return true
    }

    func recordingResult(fileDuration: Duration) -> Media? {
        guard recording != nil else { return nil }
        return fileDuration < Self.minimumVideo ? .photo : .video
    }

    mutating func showReview(_ media: Media) {
        switch (phase, media) {
        case (.idle, .photo), (.recording, _):
            phase = .review(media)
        default:
            break
        }
    }

    mutating func reset() { phase = .idle }
    mutating func deny() { phase = .denied }

    mutating func makeUnavailable(_ reason: Unavailability) {
        if reason == .sessionFailed { _ = finishSessionRecovery() }
        phase = .unavailable(reason)
    }

    mutating func beginSessionRecovery() -> Bool {
        guard sessionRecovery == .available else { return false }
        sessionRecovery = .restarting
        return true
    }

    mutating func finishSessionRecovery() -> Bool {
        guard sessionRecovery == .restarting else { return false }
        sessionRecovery = .used
        return true
    }
}

struct SelfieCaptureContext: Equatable, Sendable {
    let isCheckOut: Bool
    var originalTime: Date?

    func stamp(now: Date, calendar: Calendar) -> Stamp {
        let time = originalTime ?? now
        return Stamp(
            isCheckOut: isCheckOut,
            isRetake: originalTime != nil,
            time: time,
            clock: DayText.clock(time, calendar: calendar)
        )
    }

    struct Stamp: Equatable, Sendable {
        let isCheckOut: Bool
        let isRetake: Bool
        let time: Date
        let clock: String

        var milestone: String { isCheckOut ? "Ra" : "Vào" }
        var action: String { isCheckOut ? "ra về" : "có mặt" }
        var cardLabel: String { "\(milestone) \(clock)" }
        var pillLabel: String { isRetake ? "Chụp lại · \(cardLabel)" : "\(milestone) · \(clock)" }
        var spokenMilestone: String { "\(isCheckOut ? "ra" : "vào") lúc \(clock)" }
        var spokenPill: String {
            isRetake ? "Chụp lại ảnh \(spokenMilestone)" : "Đang chụp \(action) lúc \(clock)"
        }
    }
}
