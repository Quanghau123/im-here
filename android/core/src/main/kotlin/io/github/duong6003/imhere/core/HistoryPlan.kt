package io.github.duong6003.imhere.core

import java.time.Instant
import java.time.YearMonth
import java.time.ZoneId
import java.time.format.DateTimeFormatter

data class HistoryDay(val key: DayKey, val day: Int, val kind: Kind) {
    sealed interface Kind {
        data class Photo(val checkIn: CheckIn) : Kind
        data object Off : Kind
        data object Missed : Kind
        data object NonWork : Kind
        data object Skipped : Kind
        data object Today : Kind
        data object Future : Kind
    }

    fun pastHalfDayStatus(todayKey: DayKey): HalfDayStatus? =
        if (key < todayKey) (kind as? Kind.Photo)?.checkIn?.halfDayStatus else null
}

data class HistoryMonth(
    val month: YearMonth,
    val title: String,
    val leadingBlanks: Int,
    val days: List<HistoryDay>,
    val attendance: StreakRules.MonthAttendance,
    val isCurrentMonth: Boolean,
) {
    val showsFullMonthStamp: Boolean
        get() = !isCurrentMonth && leadingBlanks >= 4 &&
            attendance.required > 0 && attendance.present == attendance.required
}

data class HistorySummary(
    val month: Int,
    val attendance: StreakRules.MonthAttendance,
    val completeDays: Int,
    val pastHalfDays: Map<HalfDayStatus, Int>,
    val averageArrival: StreakRules.Arrival?,
    val averageWorkedMinutes: Int?,
    val earlyAverageMinutes: Int?,
)

object HistoryPlan {
    fun summary(data: AttendanceData, today: Instant, calendar: ZoneId): HistorySummary {
        val todayStart = calendar.startOfDay(today)
        val month = YearMonth.from(todayStart)
        val arrival = StreakRules.averageArrival(data, today, calendar)
        var completeDays = 0
        val pastHalfDays = mutableMapOf<HalfDayStatus, Int>()
        for ((key, entry) in data.checkins) {
            val day = calendar.date(key)?.atZone(calendar) ?: continue
            if (YearMonth.from(day) != month || day.isAfter(todayStart) || !StreakRules.isDue(data, day)) continue
            val status = entry.halfDayStatus
            if (status == null) {
                completeDays++
            } else if (day.isBefore(todayStart)) {
                pastHalfDays[status] = (pastHalfDays[status] ?: 0) + 1
            }
        }
        return HistorySummary(
            month = month.monthValue,
            attendance = StreakRules.monthAttendance(data, today, today, calendar),
            completeDays = completeDays,
            pastHalfDays = pastHalfDays,
            averageArrival = arrival,
            averageWorkedMinutes = StreakRules.averageWorkedMinutes(data, today, calendar),
            earlyAverageMinutes = arrival?.let {
                (data.workStartHour * 60 + data.workStartMinute - it.hour * 60 - it.minute)
                    .takeIf { minutes -> minutes > 0 }
            },
        )
    }

    fun months(data: AttendanceData, today: Instant, calendar: ZoneId): List<HistoryMonth> {
        val todayStart = calendar.startOfDay(today)
        val todayDate = todayStart.toLocalDate()
        val currentMonth = YearMonth.from(todayDate)
        val earliest = data.checkins.keys.asSequence().mapNotNull(calendar::date)
            .filter { it <= todayStart.toInstant() }.minOrNull() ?: return emptyList()
        val firstDate = earliest.atZone(calendar).toLocalDate()
        val firstMonth = YearMonth.from(firstDate)

        return generateSequence(currentMonth) { it.minusMonths(1) }
            .take(120).takeWhile { it >= firstMonth }.map { month ->
                val first = month.atDay(1)
                val isCurrent = month == currentMonth
                val lastDay = if (isCurrent) {
                    minOf(month.lengthOfMonth(), todayDate.dayOfMonth + 7 - todayDate.dayOfWeek.value)
                } else month.lengthOfMonth()
                val days = (1..lastDay).map dayCell@{ day ->
                    val date = month.atDay(day)
                    val local = date.atStartOfDay(calendar)
                    if (local.toLocalDate() != date) {
                        return@dayCell HistoryDay(date.format(DateTimeFormatter.ISO_LOCAL_DATE), day, HistoryDay.Kind.Skipped)
                    }
                    val key = local.dayKey()
                    val entry = data.checkins[key]
                    val kind = when {
                        entry != null -> HistoryDay.Kind.Photo(entry)
                        date > todayDate -> HistoryDay.Kind.Future
                        key in data.offDays -> HistoryDay.Kind.Off
                        date == todayDate && StreakRules.isDue(data, local) -> HistoryDay.Kind.Today
                        date < todayDate && date >= firstDate && StreakRules.isDue(data, local) -> HistoryDay.Kind.Missed
                        else -> HistoryDay.Kind.NonWork
                    }
                    HistoryDay(key, day, kind)
                }
                HistoryMonth(
                    month = month,
                    title = DayText.monthTitle(month.year, month.monthValue, currentMonth.year),
                    leadingBlanks = first.dayOfWeek.value - 1,
                    days = days,
                    attendance = StreakRules.monthAttendance(data, month, todayStart, earliest),
                    isCurrentMonth = isCurrent,
                )
            }.toList()
    }
}
