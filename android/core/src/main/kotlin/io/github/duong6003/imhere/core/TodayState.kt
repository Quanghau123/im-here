package io.github.duong6003.imhere.core

import java.time.Instant
import java.time.ZoneId

data class TodayState(
    val kind: Kind,
    val status: String,
    val bigDisplay: String,
    val displayMode: DisplayMode,
    val action: Action?,
    val isNearWorkEnd: Boolean,
) {
    enum class Kind {
        beforeStart, late, checkedIn, checkedOut, off, notWorkDay, firstDay,
    }

    enum class DisplayMode {
        clock, arrival, worked,
    }

    enum class Action(val title: String) {
        markOff("Hôm nay nghỉ"),
        cancelOff("Huỷ ngày nghỉ"),
        markOvertime("Hôm nay tăng ca"),
        cancelOvertime("Huỷ tăng ca"),
    }

    val canHoldToCheckIn: Boolean
        get() = when (kind) {
            Kind.beforeStart, Kind.late, Kind.notWorkDay, Kind.firstDay -> true
            Kind.checkedIn, Kind.checkedOut, Kind.off -> false
        }

    val canHoldToCheckOut: Boolean
        get() = kind == Kind.checkedIn

    val canHold: Boolean
        get() = canHoldToCheckIn || canHoldToCheckOut

    val canCheckIn: Boolean
        get() = canHoldToCheckIn

    companion object {
        fun make(
            data: AttendanceData,
            now: Instant,
            calendar: ZoneId,
            requiresCheckOutPhoto: Boolean = false,
        ): TodayState {
            val local = now.atZone(calendar)
            val key = local.dayKey()
            val workEndMinutes = data.workEndHour * 60 + data.workEndMinute
            val isNearWorkEnd = local.minuteOfDay >= workEndMinutes - 60

            val checkIn = data.checkins[key]
            if (checkIn != null) {
                val arrivalTime = checkIn.arrivalTime
                if (arrivalTime == null) {
                    return TodayState(Kind.checkedOut, "Thiếu giờ vào", "—",
                        DisplayMode.worked, action = null, isNearWorkEnd = isNearWorkEnd)
                }
                val worked = StreakRules.workedMinutes(checkIn)
                if (worked != null && (!requiresCheckOutPhoto || checkIn.checkOut?.photoFile != null)) {
                    return TodayState(
                        kind = Kind.checkedOut,
                        status = "Trọn vẹn một ngày",
                        bigDisplay = DayText.clock(hour = worked / 60, minute = worked % 60),
                        displayMode = DisplayMode.worked,
                        action = null,
                        isNearWorkEnd = isNearWorkEnd,
                    )
                }

                val minutes = StreakRules.minutesFromStart(arrivalTime, data, calendar)
                return TodayState(
                    kind = Kind.checkedIn,
                    status = checkedInStatus(minutes),
                    bigDisplay = DayText.clock(arrivalTime, calendar),
                    displayMode = DisplayMode.arrival,
                    action = null,
                    isNearWorkEnd = isNearWorkEnd,
                )
            }

            val currentClock = DayText.clock(now, calendar)
            if (key in data.offDays) {
                return TodayState(
                    Kind.off, "Nghỉ ngơi đi, streak vẫn giữ", currentClock,
                    DisplayMode.clock, Action.cancelOff, isNearWorkEnd,
                )
            }

            val isWorkDay = local.weekday in data.workDays
            val isOvertime = key in data.overtimeDays
            if (!isWorkDay && !isOvertime) {
                return TodayState(
                    Kind.notWorkDay, "Hôm nay được nghỉ", currentClock,
                    DisplayMode.clock, Action.markOvertime, isNearWorkEnd,
                )
            }

            val action = if (isOvertime && !isWorkDay) Action.cancelOvertime else Action.markOff
            if (data.checkins.isEmpty()) {
                return TodayState(
                    Kind.firstDay, "Ngày đầu tiên. Giữ thẻ để bắt đầu", currentClock,
                    DisplayMode.clock, action.takeIf { it == Action.cancelOvertime }, isNearWorkEnd,
                )
            }

            val minutes = StreakRules.minutesFromStart(now, data, calendar)
            val kind = if (minutes <= 0) Kind.beforeStart else Kind.late
            val status = when {
                minutes < 0 -> "Còn ${DayText.duration(minutes)} tới giờ làm"
                minutes == 0 -> "Tới giờ làm rồi"
                minutes <= 60 -> "Muộn ${DayText.duration(minutes)}, vẫn kịp mà"
                else -> "Chưa có mặt hôm nay, giữ thẻ là xong"
            }
            return TodayState(kind, status, currentClock, DisplayMode.clock, action, isNearWorkEnd)
        }

        private fun checkedInStatus(minutesFromStart: Int): String {
            if (minutesFromStart > 0) return "Có mặt là được rồi"
            return "Có mặt ${arrival(minutesFromStart)}"
        }

        fun arrival(minutesFromStart: Int): String {
            if (minutesFromStart == 0) return "đúng giờ"
            val amount = DayText.duration(minutesFromStart)
            return if (minutesFromStart < 0) "sớm $amount" else "muộn $amount"
        }
    }
}
