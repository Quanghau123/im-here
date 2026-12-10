@file:UseContextualSerialization(Instant::class)

package io.github.duong6003.imhere.core

import java.time.Instant
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseContextualSerialization

typealias DayKey = String

enum class PhotoKind {
    checkIn,
    checkOut;

    val other: PhotoKind
        get() = if (this == checkIn) checkOut else checkIn
}

@Serializable
data class CheckOut(
    val time: Instant,
    val photoFile: String? = null,
    val videoFile: String? = null,
)

@Serializable
data class CheckIn(
    val time: Instant,
    val photoFile: String,
    val videoFile: String? = null,
    val checkOut: CheckOut? = null,
)

@Serializable
data class AttendanceData(
    val checkins: Map<DayKey, CheckIn> = emptyMap(),
    val workDays: Set<Int> = setOf(2, 3, 4, 5, 6),
    val offDays: Set<DayKey> = emptySet(),
    val overtimeDays: Set<DayKey> = emptySet(),
    val workStartHour: Int = 9,
    val workStartMinute: Int = 0,
    val remindersOn: Boolean = true,
    val workEndHour: Int = 18,
    val workEndMinute: Int = 0,
    val checkoutRemindersOn: Boolean = false,
    val photoRetentionDays: Int? = null,
    val compactPhotos: Boolean = false,
    val reminderRepeats: Int = 1,
    val reminderRepeatMinutes: Int = 10,
    val alarmRemindersOn: Boolean = false,
)
