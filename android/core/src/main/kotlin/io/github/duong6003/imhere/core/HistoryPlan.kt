package io.github.duong6003.imhere.core

import java.time.Instant
import java.time.YearMonth
import java.time.ZoneId

data class HistoryDay(val key: DayKey, val day: Int, val kind: Kind) {
    sealed interface Kind {
        data class Photo(val checkIn: CheckIn) : Kind
        data object Off : Kind
        data object Missed : Kind
        data object NonWork : Kind
        data object Today : Kind
        data object Future : Kind
    }

    fun isIncomplete(todayKey: DayKey): Boolean =
        key < todayKey && kind is Kind.Photo && kind.checkIn.checkOut?.photoFile == null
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
    val averageArrival: StreakRules.Arrival?,
    val averageWorkedMinutes: Int?,
    val earlyAverageMinutes: Int?,
)

object HistoryPlan {
    fun summary(data: AttendanceData, today: Instant, calendar: ZoneId): HistorySummary {
        val todayStart = calendar.startOfDay(today)
        val month = YearMonth.from(todayStart)
        val arrival = StreakRules.averageArrival(data, today, calendar)
        val completeDays = data.checkins.count { (key, entry) ->
            if (entry.checkOut?.photoFile == null) return@count false
            val day = calendar.date(key)?.atZone(calendar) ?: return@count false
            YearMonth.from(day) == month && day.toLocalDate() <= todayStart.toLocalDate() &&
                StreakRules.isDue(data, day)
        }
        return HistorySummary(
            month = month.monthValue,
            attendance = StreakRules.monthAttendance(data, today, today, calendar),
            completeDays = completeDays,
            averageArrival = arrival,
            averageWorkedMinutes = StreakRules.averageWorkedMinutes(data, today, calendar),
            earlyAverageMinutes = arrival?.let {
                (data.workStartHour * 60 + data.workStartMinute - it.hour * 60 - it.minute)
                    .takeIf { minutes -> minutes > 0 }
            },
        )
    }

    fun months(data: AttendanceData, today: Instant, calendar: ZoneId): List<HistoryMonth> {
        val todayDate = today.atZone(calendar).toLocalDate()
        val currentMonth = YearMonth.from(todayDate)
        val earliest = data.checkins.keys.asSequence().mapNotNull(calendar::date)
            .map { it.atZone(calendar).toLocalDate() }
            .filter { it <= todayDate }.minOrNull() ?: return emptyList()
        val firstMonth = YearMonth.from(earliest)

        return generateSequence(currentMonth) { it.minusMonths(1) }
            .take(120).takeWhile { it >= firstMonth }.map { month ->
                val first = month.atDay(1)
                val isCurrent = month == currentMonth
                val lastDay = if (isCurrent) {
                    minOf(month.lengthOfMonth(), todayDate.dayOfMonth + 7 - todayDate.dayOfWeek.value)
                } else month.lengthOfMonth()
                val days = (1..lastDay).map { day ->
                    val date = month.atDay(day)
                    val local = date.atStartOfDay(calendar)
                    val key = local.dayKey()
                    val entry = data.checkins[key]
                    val kind = when {
                        entry != null -> HistoryDay.Kind.Photo(entry)
                        date > todayDate -> HistoryDay.Kind.Future
                        key in data.offDays -> HistoryDay.Kind.Off
                        date == todayDate && StreakRules.isDue(data, local) -> HistoryDay.Kind.Today
                        date < todayDate && date >= earliest && StreakRules.isDue(data, local) -> HistoryDay.Kind.Missed
                        else -> HistoryDay.Kind.NonWork
                    }
                    HistoryDay(key, day, kind)
                }
                HistoryMonth(
                    month = month,
                    title = DayText.monthTitle(month.year, month.monthValue, currentMonth.year),
                    leadingBlanks = first.dayOfWeek.value - 1,
                    days = days,
                    attendance = StreakRules.monthAttendance(data, first.atStartOfDay(calendar).toInstant(), today, calendar),
                    isCurrentMonth = isCurrent,
                )
            }.toList()
    }
}
