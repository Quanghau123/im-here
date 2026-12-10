package io.github.duong6003.imhere.core

import java.time.Instant
import java.time.ZoneId
import java.util.Locale
import kotlin.math.abs

object DayText {
    fun clock(date: Instant, calendar: ZoneId): String {
        val local = date.atZone(calendar)
        return clock(local.hour, local.minute)
    }

    fun clock(hour: Int, minute: Int): String =
        "$hour:" + if (minute < 10) "0$minute" else "$minute"

    fun weekdayName(weekday: Int): String = when (weekday) {
        1 -> "Chủ Nhật"
        2 -> "Thứ Hai"
        3 -> "Thứ Ba"
        4 -> "Thứ Tư"
        5 -> "Thứ Năm"
        6 -> "Thứ Sáu"
        else -> "Thứ Bảy"
    }

    fun header(date: Instant, calendar: ZoneId): String =
        long(date, calendar).uppercase(Locale.forLanguageTag("vi-VN"))

    fun long(date: Instant, calendar: ZoneId): String {
        val local = date.atZone(calendar)
        return "${weekdayName(local.weekday)}, ${local.dayOfMonth} tháng ${local.monthValue}"
    }

    fun short(date: Instant, calendar: ZoneId): String {
        val local = date.atZone(calendar)
        return "${weekdayName(local.weekday)} ${local.dayOfMonth}/${local.monthValue}"
    }

    fun duration(minutes: Int): String {
        val total = abs(minutes.toLong())
        val hours = total / 60
        val rest = total % 60
        if (hours == 0L) return "$rest phút"
        return if (rest == 0L) "$hours giờ" else "$hours giờ $rest phút"
    }

    fun shortDuration(minutes: Int): String {
        val total = abs(minutes.toLong())
        val hours = total / 60
        val rest = total % 60
        if (hours == 0L) return "${rest}p"
        return if (rest == 0L) "${hours}g" else "${hours}g ${rest}p"
    }

    fun monthTitle(year: Int, month: Int, currentYear: Int): String =
        if (year == currentYear) "Tháng $month" else "Tháng $month, $year"
}
