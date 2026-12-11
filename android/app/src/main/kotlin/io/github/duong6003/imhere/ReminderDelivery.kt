package io.github.duong6003.imhere

import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.PlannedReminder
import io.github.duong6003.imhere.core.ReminderPlanner
import io.github.duong6003.imhere.core.dayKey
import java.time.Instant
import java.time.ZoneId

internal val PlannedReminder.attendanceDay get() =
    id.removePrefix(ReminderPlanner.idPrefix).removePrefix("out.").substringBefore('.')

internal val PlannedReminder.isCheckout get() = id.startsWith(ReminderPlanner.idPrefix + "out.")
internal val PlannedReminder.alarmTitle get() = if (isCheckout) "Tới giờ ra về rồi" else "Tới giờ có mặt rồi"

internal fun remindersForDelivery(data: AttendanceData, now: Instant, zone: ZoneId): List<PlannedReminder> {
    val day = zone.dayKey(now)
    return ReminderPlanner.forDay(data, now, zone).filter { zone.dayKey(it.fireDate) == day }
}
