package io.github.duong6003.imhere.core

import java.time.Instant
import java.time.ZoneId
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test
import org.junit.jupiter.params.ParameterizedTest
import org.junit.jupiter.params.provider.CsvSource

class CalendarTest {
    @ParameterizedTest
    @CsvSource(
        "2026-03-08T05:00:00Z, 2, 2026-03-08T07:00:00Z",
        "2026-11-01T04:00:00Z, 1, 2026-11-01T05:30:00Z",
    )
    fun remindersUseSwiftDaylightSavingPolicy(now: Instant, hour: Int, expected: Instant) {
        val calendar = ZoneId.of("America/New_York")
        val data = AttendanceData(workDays = setOf(1), workStartHour = hour, workStartMinute = 30, reminderRepeats = 0)
        assertEquals(expected, ReminderPlanner.plan(data, now, calendar, days = 1).single().fireDate)
    }

    @Test
    fun streakCrossesASkippedLocalDate() {
        val calendar = ZoneId.of("Pacific/Apia")
        val today = Instant.parse("2011-12-30T10:00:00Z")
        val yesterday = Instant.parse("2011-12-29T10:00:00Z")
        val data = AttendanceData(
            checkins = mapOf(
                "2011-12-29" to CheckIn(yesterday, "2011-12-29.jpg"),
                "2011-12-31" to CheckIn(today, "2011-12-31.jpg"),
            ),
            workDays = (1..7).toSet(),
        )
        assertEquals(null, calendar.date("2011-12-30"))
        assertEquals(2, StreakRules.streak(data, today, calendar))
        assertEquals(2, StreakRules.bestStreak(data, today, calendar))
    }
}
