import Foundation
import Testing
@testable import ImHereFeature

struct SelfieCaptureStateTests {
    @Test func photoReviewAndRetake() {
        var state = SelfieCaptureState()
        #expect(state.phase == .idle)
        state.showReview(.video)
        #expect(state.phase == .idle)
        state.showReview(.photo)
        #expect(state.phase == .review(.photo))
        #expect(state.isReview)
        let started = state.beginRecording(at: .zero, handsFree: false)
        #expect(!started)
        state.reset()
        #expect(state.phase == .idle)
    }

    @Test func recordingStopsOnceAndFreezesProgress() throws {
        let limit = Duration.seconds(VideoProcessor.maxDurationSeconds)
        var state = SelfieCaptureState()
        let started = state.beginRecording(at: .seconds(10), handsFree: false)
        #expect(started)
        let startedAgain = state.beginRecording(at: .seconds(11), handsFree: false)
        #expect(!startedAgain)
        let recording = try #require(state.recording)
        #expect(recording.elapsed(at: .zero, limit: limit) == .zero)
        #expect(recording.progress(at: .seconds(12.5), limit: limit) == 0.5)
        #expect(recording.elapsed(at: .seconds(20), limit: limit) == .seconds(5))
        #expect(recording.progress(at: .seconds(20), limit: limit) == 1)

        let ended = state.endRecording(at: .seconds(12))
        #expect(ended)
        let endedAgain = state.endRecording(at: .seconds(13))
        #expect(!endedAgain)
        let stopped = try #require(state.recording)
        #expect(stopped.elapsed(at: .seconds(25), limit: limit) == .seconds(2))
        #expect(state.recordingResult(fileDuration: .seconds(2)) == .video)
        state.showReview(.video)
        #expect(state.phase == .review(.video))
    }

    @Test(arguments: [399, 400, 5_000])
    func shortMovieFallsBackToPhoto(_ milliseconds: Int) {
        var state = SelfieCaptureState()
        let started = state.beginRecording(at: .zero, handsFree: true)
        #expect(started)
        #expect(state.recording?.handsFree == true)
        let expected: SelfieCaptureState.Media = milliseconds < 400 ? .photo : .video
        #expect(state.recordingResult(fileDuration: .milliseconds(milliseconds)) == expected)
        state.showReview(expected)
        #expect(state.phase == .review(expected))
    }

    @Test func deniedAndUnavailableCanRecover() {
        var state = SelfieCaptureState()
        state.deny()
        #expect(state.phase == .denied)
        let started = state.beginRecording(at: .zero, handsFree: false)
        #expect(!started)
        state.showReview(.photo)
        #expect(state.phase == .denied)

        state.makeUnavailable(.missingCamera)
        #expect(state.phase == .unavailable(.missingCamera))
        #expect(state.recordingResult(fileDuration: .seconds(1)) == nil)
        state.reset()
        #expect(state.phase == .idle)
        let recovered = state.beginRecording(at: .zero, handsFree: false)
        #expect(recovered)
    }

    @Test(arguments: [false, true])
    func mediaServicesResetAllowsOnlyOneAutomaticRestart(restarted: Bool) {
        var state = SelfieCaptureState()
        let started = state.beginSessionRecovery()
        #expect(started)
        let startedAgain = state.beginSessionRecovery()
        #expect(!startedAgain)

        if restarted {
            let finished = state.finishSessionRecovery()
            #expect(finished)
        } else {
            state.makeUnavailable(.sessionFailed)
        }
        state.reset()
        let restartedAgain = state.beginSessionRecovery()
        #expect(!restartedAgain)
        let finishedAgain = state.finishSessionRecovery()
        #expect(!finishedAgain)
    }

    @Test func liveStampUsesThePassedCalendarAndTime() throws {
        let calendar = try vietnamCalendar()
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 8, minute: 4)))
        let checkIn = SelfieCaptureContext(isCheckOut: false).stamp(now: now, calendar: calendar)
        #expect(checkIn.time == now)
        #expect(checkIn.pillLabel == "Vào · 8:04")
        #expect(checkIn.cardLabel == "Vào 8:04")
        #expect(checkIn.spokenPill == "Đang chụp có mặt lúc 8:04")

        let later = now.addingTimeInterval(10 * 3600 + 60)
        let checkOut = SelfieCaptureContext(isCheckOut: true).stamp(now: later, calendar: calendar)
        #expect(checkOut.pillLabel == "Ra · 18:05")
        #expect(checkOut.spokenPill == "Đang chụp ra về lúc 18:05")
    }

    @Test(arguments: [false, true])
    func retakePreservesOriginalTime(_ isCheckOut: Bool) throws {
        let calendar = try vietnamCalendar()
        let original = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 17, minute: 45)))
        let context = SelfieCaptureContext(isCheckOut: isCheckOut, originalTime: original)
        let stamp = context.stamp(now: original.addingTimeInterval(3600), calendar: calendar)
        #expect(stamp.time == original)
        #expect(stamp.pillLabel == (isCheckOut ? "Chụp lại · Ra 17:45" : "Chụp lại · Vào 17:45"))
        #expect(stamp.spokenPill == (isCheckOut ? "Chụp lại ảnh ra lúc 17:45" : "Chụp lại ảnh vào lúc 17:45"))
    }

    private func vietnamCalendar() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Ho_Chi_Minh"))
        return calendar
    }
}
