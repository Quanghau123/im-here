package io.github.duong6003.imhere.core

import java.time.Instant
import java.time.ZoneId

data class PlannedReminder(
    val id: String,
    val fireDate: Instant,
    val body: String,
    val usesAlarm: Boolean = false,
)

object ReminderPlanner {
    const val idPrefix = "imhere.reminder."
    const val maxRepeats = 3

    fun plan(data: AttendanceData, now: Instant, calendar: ZoneId, days: Int = 14): List<PlannedReminder> {
        if (days <= 0) return emptyList()

        val todayStart = calendar.startOfDay(now)
        val reminders = mutableListOf<PlannedReminder>()
        val repeats = data.reminderRepeats.coerceIn(0, maxRepeats)
        val repeatIntervalSeconds = data.reminderRepeatMinutes.coerceAtLeast(1) * 60L

        fun appendReminders(id: String, time: Instant, body: String) {
            for (index in 0..repeats) {
                val fireDate = time.plusSeconds(index * repeatIntervalSeconds)
                if (fireDate <= now) continue
                val suffix = if (index == 0) "" else ".$index"
                reminders += PlannedReminder(idPrefix + id + suffix, fireDate, body, index > 0 && data.alarmRemindersOn)
            }
        }

        if (data.remindersOn) {
            val streak = StreakRules.streak(data, today = now, calendar)
            val body = if (streak > 0) {
                "Streak $streak ngày đang chờ bạn đó."
            } else {
                "Chưa thấy bạn đâu, giữ thẻ để có mặt nhé."
            }
            for (offset in 0 until days) {
                val day = todayStart.addingDays(offset)
                val key = day.dayKey()
                if (!StreakRules.isDue(data, day) || key in data.checkins) continue
                val start = day.dateBySettingHour(data.workStartHour, data.workStartMinute) ?: continue
                appendReminders(key, start, body)
            }
        }

        if (data.checkoutRemindersOn) {
            val todayKey = calendar.dayKey(now)
            val todayCheckIn = data.checkins[todayKey]
            if (todayCheckIn != null && todayCheckIn.checkOut == null) {
                val end = todayStart.dateBySettingHour(data.workEndHour, data.workEndMinute)
                if (end != null) {
                    appendReminders("out.$todayKey", end, "Tới giờ về rồi, giữ thẻ để ra về nhé.")
                }
            }
        }

        return reminders.sortedBy { it.fireDate }
    }
}
