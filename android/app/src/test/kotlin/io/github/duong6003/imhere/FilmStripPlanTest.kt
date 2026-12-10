package io.github.duong6003.imhere

import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.CheckIn
import java.time.Instant
import java.time.ZoneId
import java.time.ZoneOffset
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test

class FilmStripPlanTest {
    private val zone = ZoneOffset.UTC
    private val friday = Instant.parse("2026-12-11T10:42:00Z")

    @Test
    fun `film includes photos off and missed days up to today and skips the weekend ahead`() {
        val entry = CheckIn(Instant.parse("2026-12-04T08:12:00Z"), "in.jpg")
        val data = AttendanceData(
            checkins = mapOf("2026-12-04" to entry, "2026-12-10" to entry),
            offDays = setOf("2026-12-08"),
        )
        val frames = filmFrames(data, friday, zone)

        assertEquals(listOf("04", "07", "08", "09", "10", "11", "14"), frames.map { it.key.takeLast(2) })
        assertEquals(listOf(FilmFrame.Kind.Photo, FilmFrame.Kind.Missed, FilmFrame.Kind.Off,
            FilmFrame.Kind.Missed, FilmFrame.Kind.Photo, FilmFrame.Kind.Today, FilmFrame.Kind.Next), frames.map { it.kind })
        assertEquals("Thứ Hai", frames.last().label)
    }

    @Test
    fun `empty history starts at today and overtime can be the next frame`() {
        val data = AttendanceData(overtimeDays = setOf("2026-12-12"))

        assertEquals(listOf("Hôm nay", "Mai"), filmFrames(data, friday, zone).map { it.label })
        assertEquals(listOf("Hôm nay"), filmFrames(data.copy(workDays = emptySet(), overtimeDays = emptySet()), friday, zone)
            .map { it.label })
    }

    @Test
    fun `skipped Apia date cannot duplicate today in the film strip`() {
        val apia = ZoneId.of("Pacific/Apia")
        val now = Instant.parse("2011-12-30T22:00:00Z")
        val data = AttendanceData(
            checkins = mapOf("2011-12-29" to CheckIn(now.minusSeconds(86_400), "in.jpg")),
            workDays = (1..7).toSet(),
        )

        assertEquals(listOf("2011-12-29", "2011-12-31", "2012-01-01"), filmFrames(data, now, apia).map { it.key })
    }

    @Test
    fun `only the last 14 past frames are included`() {
        val first = CheckIn(Instant.parse("2026-11-02T08:12:00Z"), "in.jpg")
        val data = AttendanceData(checkins = mapOf("2026-11-02" to first))
        val frames = filmFrames(data, friday, zone)

        assertEquals(16, frames.size)
        assertEquals("2026-11-23", frames.first().key)
        assertEquals(FilmFrame.Kind.Today, frames[14].kind)
    }
}
