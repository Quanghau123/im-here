package io.github.duong6003.imhere.core

import java.time.DateTimeException
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.temporal.ChronoField

fun ZoneId.dayKey(date: Instant): DayKey = date.atZone(this).dayKey()

fun ZoneId.date(key: DayKey): Instant? {
    val pieces = key.split('-')
    if (pieces.size != 3) return null
    val year = pieces[0].toIntOrNull() ?: return null
    val month = pieces[1].toIntOrNull() ?: return null
    val day = pieces[2].toIntOrNull() ?: return null

    val date = try {
        LocalDate.of(year, month, day).atStartOfDay().atZone(this)
    } catch (_: DateTimeException) {
        return null
    }
    return date.takeIf { it.dayKey() == key }?.toInstant()
}

internal fun ZonedDateTime.dayKey(): DayKey {
    val year = get(ChronoField.YEAR_OF_ERA).toString().padStart(4, '0')
    val month = monthValue.toString().padStart(2, '0')
    val day = dayOfMonth.toString().padStart(2, '0')
    return "$year-$month-$day"
}

// Foundation numbers weekdays from Sunday. java.time starts from Monday.
internal val ZonedDateTime.weekday: Int
    get() = dayOfWeek.value % 7 + 1

internal val ZonedDateTime.minuteOfDay: Int
    get() = hour * 60 + minute

internal fun ZoneId.startOfDay(date: Instant): ZonedDateTime =
    date.atZone(this).toLocalDate().atStartOfDay(this)

internal fun ZonedDateTime.addingDays(days: Int): ZonedDateTime {
    if (days == 0) return this

    // Foundation advances by 24-hour days, then preserves wall time when the offset changes.
    val shifted = plusHours(days * 24L)
    val adjusted = if (shifted.toLocalTime() == toLocalTime()) {
        shifted
    } else {
        val candidate = shifted.plusSeconds((offset.totalSeconds - shifted.offset.totalSeconds).toLong())
        if (candidate.toLocalTime() != toLocalTime() && offset.totalSeconds < shifted.offset.totalSeconds) {
            shifted
        } else {
            candidate
        }
    }
    return if (days > 0) adjusted.withEarlierOffsetAtOverlap() else adjusted
}

internal fun ZonedDateTime.dateBySettingHour(hour: Int, minute: Int): Instant? {
    if (hour !in 0..23 || minute !in 0..59) return null

    val local = toLocalDate().atTime(hour, minute)
    // Swift's Calendar uses the first occurrence in an overlap and the next valid time in a gap.
    val transition = zone.rules.getTransition(local)
    return if (transition?.isGap == true) transition.instant else local.atZone(zone).toInstant()
}
