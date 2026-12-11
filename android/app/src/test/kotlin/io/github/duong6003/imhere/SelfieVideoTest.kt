package io.github.duong6003.imhere

import androidx.camera.video.VideoRecordEvent.Finalize
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test

class SelfieVideoTest {
    @Test
    fun `short clips and recordings that produced no frames become photos`() {
        assertEquals(RecordingOutcome.Photo, recordingOutcome(399, Finalize.ERROR_NONE, stopped = true))
        assertEquals(RecordingOutcome.Video, recordingOutcome(400, Finalize.ERROR_NONE, stopped = true))
        assertEquals(RecordingOutcome.Photo, recordingOutcome(0, Finalize.ERROR_NO_VALID_DATA, stopped = false))
        assertEquals(RecordingOutcome.Video, recordingOutcome(5_000, Finalize.ERROR_DURATION_LIMIT_REACHED, stopped = false))
        assertEquals(RecordingOutcome.Retry, recordingOutcome(1_000, Finalize.ERROR_ENCODING_FAILED, stopped = true))
    }

    @Test
    fun `poster timestamp falls within short clips`() {
        assertEquals(200_000L, posterTimeUs(400))
        assertEquals(300_000L, posterTimeUs(600))
        assertEquals(500_000L, posterTimeUs(601))
        assertEquals(500_000L, posterTimeUs(5_000))
    }

    @Test
    fun `export crop preserves exact seven by ten with even size and no upscaling`() {
        assertEquals(102, videoCropUnits(1080, 1920, compact = false))
        assertEquals(64, videoCropUnits(1080, 1920, compact = true))
        assertEquals(48, videoCropUnits(350, 495, compact = false))
        assertEquals(34, videoCropUnits(245, 720, compact = false))
    }
}
