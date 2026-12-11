package io.github.duong6003.imhere.core

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.temporal.ChronoUnit

data class CarePrompt(
    val dayKey: DayKey,
    val weekday: Int,
    val daysAgo: Int,
    val variant: Int,
    val kind: Kind,
) {
    enum class Kind { Missed, ForgotCheckOut }

    val message: String
        get() {
            val day = if (daysAgo == 1) "Hôm qua" else DayText.weekdayName(weekday)
            val variants = when (kind) {
                Kind.Missed -> listOf(
                    "$day nghỉ ngơi có khoẻ không? Chào mừng quay lại nhé.",
                    "$day không thấy bạn ghé. Hôm nay cứ bắt nhịp lại nhẹ nhàng nha.",
                    "$day bận quá hay nghỉ thế? Mừng bạn trở lại hôm nay.",
                    "Mình vẫn ở đây chờ. Hôm nay mình bắt đầu nhịp mới thật êm nhé.",
                )
                Kind.ForgotCheckOut -> listOf(
                    "$day về vội quên chụp ra về rồi nhỉ? Hôm nay nhớ nhắn lúc tan nhé.",
                    "$day tan làm quên chụp lúc về hả? Không sao đâu, chuỗi vẫn giữ nguyên.",
                    "$day về sớm mà quên chào mình rồi. Nay tan làm nhớ chụp nhé.",
                    "$day chưa kịp chụp lúc về — chuỗi vẫn còn, hôm nay làm trọn vẹn nha.",
                )
            }
            return variants[variant]
        }

    val widgetMessage: String
        get() = when (kind) {
            Kind.Missed -> if (daysAgo == 1) "Hôm qua ổn không?" else "${DayText.weekdayName(weekday)} có ổn không?"
            Kind.ForgotCheckOut -> if (daysAgo == 1) "Qua quên chụp ra nhỉ?" else {
                val shortDay = if (weekday == 1) "CN" else "T$weekday"
                "$shortDay quên chụp ra nhỉ?"
            }
        }

    companion object {
        fun make(data: AttendanceData, dismissedKeys: Collection<DayKey>, today: Instant, calendar: ZoneId): CarePrompt? {
            val start = calendar.startOfDay(today)
            if (!StreakRules.isDue(data, start) || data.checkins[start.dayKey()]?.checkOut?.photoFile != null) return null
            val firstDay = data.checkins.keys.minOrNull() ?: return null
            for (daysAgo in 1..3) {
                val day = start.addingDays(-daysAgo)
                if (!StreakRules.isDue(data, day)) continue
                val key = day.dayKey()
                val entry = data.checkins[key]
                if (key < firstDay || key in dismissedKeys || entry?.checkOut?.photoFile != null) return null
                // Foundation's Gregorian day-in-era ordinal counts the UTC date of this instant.
                val ordinalDate = day.withZoneSameInstant(ZoneOffset.UTC).toLocalDate()
                val ordinal = ChronoUnit.DAYS.between(LocalDate.of(1, 1, 1), ordinalDate) + 1
                return CarePrompt(key, day.weekday, daysAgo, Math.floorMod(ordinal, 4L).toInt(),
                    if (entry == null) Kind.Missed else Kind.ForgotCheckOut)
            }
            return null
        }

        fun dismissedKeys(value: String): List<DayKey> = value.split(',').filter(String::isNotEmpty)

        fun recentDismissedKeys(value: String, today: Instant, calendar: ZoneId): List<DayKey> {
            val weekAgo = today.atZone(calendar).addingDays(-7).dayKey()
            return dismissedKeys(value).filter { it >= weekAgo }
        }

        fun dismiss(key: DayKey, value: String, today: Instant, calendar: ZoneId): String =
            (recentDismissedKeys(value, today, calendar) + key).toSortedSet().joinToString(",")
    }
}
