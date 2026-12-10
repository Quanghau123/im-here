package io.github.duong6003.imhere.core

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class HistoryPlanTest {
    private val zone = ZoneId.of("Asia/Ho_Chi_Minh")
    private val today = at("2026-12-09")

    @Test
    fun `empty and future-only data have no months`() {
        assertTrue(HistoryPlan.months(AttendanceData(), today, zone).isEmpty())
        val future = AttendanceData(checkins = mapOf("2026-12-10" to entry("2026-12-10")))
        assertTrue(HistoryPlan.months(future, today, zone).isEmpty())
        val summary = HistoryPlan.summary(AttendanceData(), today, zone)
        assertEquals(StreakRules.MonthAttendance(0, 0), summary.attendance)
        assertEquals(0, summary.completeDays)
        assertNull(summary.averageArrival)
        assertNull(summary.averageWorkedMinutes)
        assertNull(summary.earlyAverageMinutes)
    }

    @Test
    fun `grid starts on Monday and stops at the end of the current week`() {
        val pastPhoto = entry("2026-12-08")
        val data = AttendanceData(
            checkins = mapOf("2026-11-15" to entry("2026-11-15"), "2026-12-08" to pastPhoto),
            offDays = setOf("2026-12-07"),
        )
        val months = HistoryPlan.months(data, today, zone)
        assertEquals(listOf("Tháng 12", "Tháng 11"), months.map { it.title })
        val (dec, nov) = months
        assertEquals(1, dec.leadingBlanks)
        assertEquals(13, dec.days.size)
        assertEquals(StreakRules.MonthAttendance(1, 5), dec.attendance)
        assertEquals(HistoryDay.Kind.NonWork, dec.days[4].kind)
        assertEquals(HistoryDay.Kind.Off, dec.days[6].kind)
        assertEquals(HistoryDay.Kind.Photo(pastPhoto), dec.days[7].kind)
        assertEquals(HalfDayStatus.missingOut, dec.days[7].pastHalfDayStatus(zone.dayKey(today)))
        assertNull(dec.days[7].pastHalfDayStatus("2026-12-08"))
        assertEquals(HistoryDay.Kind.Today, dec.days[8].kind)
        assertEquals(HistoryDay.Kind.Future, dec.days[9].kind)
        assertEquals(6, nov.leadingBlanks)
        assertEquals(30, nov.days.size)
        assertEquals(StreakRules.MonthAttendance(0, 11), nov.attendance)
        assertEquals(HistoryDay.Kind.NonWork, nov.days[1].kind)
        assertEquals(HistoryDay.Kind.Missed, nov.days[15].kind)
    }

    @Test
    fun `arrival and working averages include legacy checkout time`() {
        val mon = "2026-12-07"
        val tue = "2026-12-08"
        val data = AttendanceData(checkins = mapOf(
            mon to entry(mon).copy(checkOut = CheckOut(at(mon, 17, 51))),
            tue to entry(tue, 48).copy(checkOut = CheckOut(at(tue, 17, 59), "out.jpg")),
        ))
        val summary = HistoryPlan.summary(data, today, zone)
        assertEquals(StreakRules.MonthAttendance(2, 2), summary.attendance)
        assertEquals(1, summary.completeDays)
        assertEquals(StreakRules.Arrival(8, 44), summary.averageArrival)
        assertEquals(551, summary.averageWorkedMinutes)
        assertEquals(16, summary.earlyAverageMinutes)
        assertNull(HistoryPlan.summary(data.copy(workStartHour = 8, workStartMinute = 44), today, zone).earlyAverageMinutes)
        assertNull(HistoryPlan.summary(data.copy(workStartHour = 8), today, zone).earlyAverageMinutes)
    }

    @Test
    fun `complete days include overtime through today and exclude days off and weekends`() {
        val days = (4..11).associate { day ->
            val key = "2026-12-${day.toString().padStart(2, '0')}"
            key to entry(key).copy(checkOut = CheckOut(at(key, 18), "$key-out.jpg"))
        }
        val data = AttendanceData(checkins = days, offDays = setOf("2026-12-07"), overtimeDays = setOf("2026-12-05"))
        assertEquals(5, HistoryPlan.summary(data, at("2026-12-10", 20), zone).completeDays)
    }

    @Test
    fun `past half days count each missing milestone only on due days this month`() {
        val data = AttendanceData(
            checkins = mapOf(
                "2026-11-30" to entry("2026-11-30"),
                "2026-12-04" to entry("2026-12-04").copy(checkOut = CheckOut(at("2026-12-04", 18))),
                "2026-12-05" to CheckIn(null, "", checkOut = CheckOut(at("2026-12-05", 18), "out.jpg")),
                "2026-12-06" to entry("2026-12-06"),
                "2026-12-07" to entry("2026-12-07"),
                "2026-12-09" to entry("2026-12-09"),
                "2026-12-10" to entry("2026-12-10"),
            ),
            overtimeDays = setOf("2026-12-05"),
            offDays = setOf("2026-12-07"),
        )
        val summary = HistoryPlan.summary(data, today, zone)
        assertEquals(mapOf(HalfDayStatus.missingOut to 1, HalfDayStatus.missingIn to 1), summary.pastHalfDays)
        assertEquals(0, summary.completeDays)
        val saturday = HistoryPlan.months(data, today, zone).first().days[4]
        assertEquals(HalfDayStatus.missingIn, saturday.pastHalfDayStatus(zone.dayKey(today)))
    }

    @Test
    fun `stamp needs a past full month with four free cells`() {
        val nov = (1..30).map { LocalDate.of(2026, 11, it) }
            .filter { it.dayOfWeek.value <= 5 }.associate { it.toString() to entry(it.toString()) }
        val full = AttendanceData(checkins = nov)
        val novGrid = HistoryPlan.months(full, today, zone)[1]
        assertTrue(novGrid.showsFullMonthStamp)
        assertFalse(HistoryPlan.months(full, at("2026-11-13"), zone).first().showsFullMonthStamp)
        val partial = full.copy(checkins = nov - "2026-11-10")
        assertFalse(HistoryPlan.months(partial, today, zone)[1].showsFullMonthStamp)

        val dec = (1..31).map { LocalDate.of(2026, 12, it) }
            .filter { it.dayOfWeek.value <= 5 }.associate { it.toString() to entry(it.toString()) }
        val decGrid = HistoryPlan.months(AttendanceData(checkins = dec), at("2027-01-05"), zone)[1]
        assertEquals("Tháng 12, 2026", decGrid.title)
        assertEquals(1, decGrid.leadingBlanks)
        assertFalse(decGrid.showsFullMonthStamp)
    }

    @Test
    fun `skipped Apia date keeps its grid slot but does not count toward attendance`() {
        val apia = ZoneId.of("Pacific/Apia")
        val now = Instant.parse("2011-12-30T22:00:00Z")
        val entry = CheckIn(now, "2011-12-31.jpg")
        val data = AttendanceData(
            checkins = mapOf("2011-12-29" to entry.copy(time = now.minusSeconds(86_400)), "2011-12-31" to entry),
            workDays = (1..7).toSet(),
        )

        val month = HistoryPlan.months(data, now, apia).single()
        assertEquals(month.days.size, month.days.map { it.key }.distinct().size)
        assertEquals(HistoryDay.Kind.Skipped, month.days[29].kind)
        assertEquals(HistoryDay.Kind.Photo(entry), month.days[30].kind)
        assertEquals(StreakRules.MonthAttendance(2, 2), month.attendance)
    }

    @Test
    fun `grid is capped at 120 months`() {
        val data = AttendanceData(checkins = mapOf("2010-01-01" to entry("2010-01-01")))
        assertEquals(120, HistoryPlan.months(data, today, zone).size)
    }

    private fun at(day: String, hour: Int = 9, minute: Int = 0): Instant =
        LocalDate.parse(day).atTime(hour, minute).atZone(zone).toInstant()

    private fun entry(day: String, minute: Int = 40) = CheckIn(at(day, 8, minute), "$day.jpg")
}
