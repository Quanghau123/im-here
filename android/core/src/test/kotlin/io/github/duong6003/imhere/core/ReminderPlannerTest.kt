package io.github.duong6003.imhere.core

import java.time.LocalDate
import java.time.ZoneId
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class ReminderPlannerTest {
    @Test
    fun fullFortnightStaysUnderTheNotificationLimit() {
        val calendar = ZoneId.of("Asia/Ho_Chi_Minh")
        val now = LocalDate.of(2026, 12, 9).atStartOfDay(calendar).toInstant()
        val data = AttendanceData(
            workDays = (1..7).toSet(),
            checkoutRemindersOn = true,
            reminderRepeats = 99,
        )

        val reminders = ReminderPlanner.plan(data, now, calendar)
        assertTrue(reminders.size <= 63, "Planned ${reminders.size} reminders")
    }
}
