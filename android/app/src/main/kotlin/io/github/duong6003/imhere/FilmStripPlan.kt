package io.github.duong6003.imhere

import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.DayKey
import io.github.duong6003.imhere.core.DayText
import io.github.duong6003.imhere.core.StreakRules
import io.github.duong6003.imhere.core.dayKey
import java.time.Instant
import java.time.ZoneId

internal data class FilmFrame(val key: DayKey, val label: String, val kind: Kind) {
    enum class Kind { Photo, Off, Missed, Today, Next }
}

internal fun filmFrames(data: AttendanceData, now: Instant, zone: ZoneId): List<FilmFrame> {
    val today = now.atZone(zone).toLocalDate()
    val earliest = data.checkins.keys.minOrNull()
    val past = mutableListOf<FilmFrame>()
    if (earliest != null) {
        for (offset in 1..366) {
            val date = today.minusDays(offset.toLong())
            val local = date.atStartOfDay(zone)
            if (local.toLocalDate() != date) continue
            val day = local.toInstant()
            val key = zone.dayKey(day)
            if (key < earliest || past.size == 14) break
            val kind = when {
                key in data.checkins -> FilmFrame.Kind.Photo
                key in data.offDays -> FilmFrame.Kind.Off
                StreakRules.isDue(data, day, zone) -> FilmFrame.Kind.Missed
                else -> continue
            }
            past += FilmFrame(key, DayText.short(day, zone), kind)
        }
    }
    return buildList {
        addAll(past.asReversed())
        add(FilmFrame(zone.dayKey(now), "Hôm nay", FilmFrame.Kind.Today))
        for (offset in 1..14) {
            val date = today.plusDays(offset.toLong())
            val local = date.atStartOfDay(zone)
            if (local.toLocalDate() != date) continue
            val day = local.toInstant()
            if (!StreakRules.isDue(data, day, zone)) continue
            val label = if (date == today.plusDays(1)) "Mai" else DayText.weekdayName(date.dayOfWeek.value % 7 + 1)
            add(FilmFrame(zone.dayKey(day), label, FilmFrame.Kind.Next))
            break
        }
    }
}
