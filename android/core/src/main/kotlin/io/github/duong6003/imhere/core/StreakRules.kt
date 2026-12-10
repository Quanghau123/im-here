package io.github.duong6003.imhere.core

import java.time.Duration
import java.time.Instant
import java.time.YearMonth
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.math.roundToInt

sealed interface StreakFlameState {
    data object Empty : StreakFlameState
    data class Half(val status: HalfDayStatus, val isToday: Boolean) : StreakFlameState
    data object Full : StreakFlameState
}

object StreakRules {
    private const val maxLookbackDays = 3650

    data class Arrival(val hour: Int, val minute: Int)
    data class MonthAttendance(val present: Int, val required: Int)

    fun isDue(data: AttendanceData, day: Instant, calendar: ZoneId): Boolean =
        isDue(data, day.atZone(calendar))

    internal fun isDue(data: AttendanceData, day: ZonedDateTime): Boolean {
        val key = day.dayKey()
        if (key in data.offDays) return false
        return day.weekday in data.workDays || key in data.overtimeDays
    }

    fun streak(data: AttendanceData, today: Instant, calendar: ZoneId): Int =
        currentRun(data, today, calendar).count()

    fun flameState(data: AttendanceData, today: Instant, calendar: ZoneId): StreakFlameState {
        val (offset, entry) = currentRun(data, today, calendar).firstOrNull() ?: return StreakFlameState.Empty
        return entry.halfDayStatus?.let { StreakFlameState.Half(it, isToday = offset == 0) } ?: StreakFlameState.Full
    }

    private fun currentRun(data: AttendanceData, today: Instant, calendar: ZoneId) = sequence {
        if (data.checkins.isEmpty()) return@sequence
        val todayStart = calendar.startOfDay(today)
        for (offset in 0 until maxLookbackDays) {
            val day = todayStart.addingDays(-offset)
            val entry = data.checkins[day.dayKey()]
            if (entry != null) {
                yield(offset to entry)
            } else if (offset > 0 && isDue(data, day)) {
                break
            }
        }
    }

    fun bestStreak(data: AttendanceData, today: Instant, calendar: ZoneId): Int {
        val todayStart = calendar.startOfDay(today)
        val earliest = data.checkins.keys.mapNotNull(calendar::date).minOrNull() ?: return 0
        if (earliest > todayStart.toInstant()) return 0

        // Count whole calendar days, including offset changes, up to the lookback limit.
        val start = earliest.atZone(calendar)
        var span = 0
        var limit = maxLookbackDays - 1
        while (span < limit) {
            val midpoint = (span + limit + 1) / 2
            if (start.addingDays(midpoint).isAfter(todayStart)) {
                limit = midpoint - 1
            } else {
                span = midpoint
            }
        }

        var best = 0
        var run = 0
        for (offset in span downTo 0) {
            val day = todayStart.addingDays(-offset)
            if (day.dayKey() in data.checkins) {
                run += 1
                best = maxOf(best, run)
            } else if (offset > 0 && isDue(data, day)) {
                run = 0
            }
        }
        return best
    }

    fun minutesFromStart(time: Instant, data: AttendanceData, calendar: ZoneId): Int =
        time.atZone(calendar).minuteOfDay - (data.workStartHour * 60 + data.workStartMinute)

    fun averageArrival(data: AttendanceData, inMonthOf: Instant, calendar: ZoneId): Arrival? {
        val month = YearMonth.from(inMonthOf.atZone(calendar))
        var total = 0
        var count = 0
        for ((key, checkIn) in data.checkins) {
            val day = calendar.date(key) ?: continue
            if (YearMonth.from(day.atZone(calendar)) != month) continue
            val arrival = checkIn.arrivalTime ?: continue
            total += arrival.atZone(calendar).minuteOfDay
            count += 1
        }
        if (count == 0) return null
        val average = (total.toDouble() / count).roundToInt()
        return Arrival(hour = average / 60, minute = average % 60)
    }

    fun workedMinutes(checkIn: CheckIn): Int? {
        val arrival = checkIn.arrivalTime ?: return null
        return checkIn.checkOut?.let { elapsedMinutes(arrival, it.time) }
    }

    fun averageWorkedMinutes(data: AttendanceData, inMonthOf: Instant, calendar: ZoneId): Int? {
        val month = YearMonth.from(inMonthOf.atZone(calendar))
        var total = 0L
        var count = 0
        for ((key, checkIn) in data.checkins) {
            val day = calendar.date(key) ?: continue
            if (YearMonth.from(day.atZone(calendar)) != month) continue
            val minutes = workedMinutes(checkIn) ?: continue
            total += minutes
            count += 1
        }
        if (count == 0) return null
        return (total.toDouble() / count).roundToInt()
    }

    fun weekWorkedMinutes(data: AttendanceData, weekOf: Instant, now: Instant, calendar: ZoneId): Int {
        val referenceStart = calendar.startOfDay(weekOf)
        val todayStart = calendar.startOfDay(now)
        val mondayOffset = (referenceStart.weekday + 5) % 7
        val weekStart = referenceStart.addingDays(-mondayOffset)
        var total = 0
        for (offset in 0 until 7) {
            val day = weekStart.addingDays(offset)
            if (day.isAfter(todayStart)) break
            val checkIn = data.checkins[day.dayKey()] ?: continue
            val worked = workedMinutes(checkIn)
            if (worked != null) {
                total += worked
            } else if (day.isEqual(todayStart)) {
                checkIn.arrivalTime?.let { total += elapsedMinutes(it, now) }
            }
        }
        return total
    }

    fun monthAttendance(
        data: AttendanceData,
        monthOf: Instant,
        today: Instant,
        calendar: ZoneId,
    ): MonthAttendance {
        val todayStart = calendar.startOfDay(today)
        val earliest = data.checkins.keys.mapNotNull(calendar::date)
            .filter { it <= todayStart.toInstant() }
            .minOrNull() ?: return MonthAttendance(present = 0, required = 0)
        return monthAttendance(data, YearMonth.from(monthOf.atZone(calendar)), todayStart, earliest)
    }

    internal fun monthAttendance(
        data: AttendanceData,
        month: YearMonth,
        todayStart: ZonedDateTime,
        earliest: Instant,
    ): MonthAttendance {
        var present = 0
        var required = 0
        for (day in 1..month.lengthOfMonth()) {
            val local = month.atDay(day)
            val date = local.atStartOfDay(todayStart.zone)
            if (date.toLocalDate() != local) continue
            if (date.isAfter(todayStart)) break
            if (date.toInstant() < earliest || !isDue(data, date)) continue
            val isPresent = date.dayKey() in data.checkins
            if (date.isEqual(todayStart) && !isPresent) continue
            required += 1
            if (isPresent) present += 1
        }
        return MonthAttendance(present, required)
    }

    private fun elapsedMinutes(start: Instant, end: Instant): Int =
        Duration.between(start, end).toMinutes().coerceAtLeast(0).toInt()
}
