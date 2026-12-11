package io.github.duong6003.imhere

import android.content.Context
import android.content.Intent
import androidx.core.net.toUri
import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.PhotoKind
import io.github.duong6003.imhere.core.TodayState
import io.github.duong6003.imhere.core.dayKey
import java.time.Instant
import java.time.ZoneId

internal enum class AppDestination(private val host: String) {
    Today("today"), Capture("capture");

    fun intent(context: Context) = Intent(Intent.ACTION_VIEW, "imin://$host".toUri(), context, MainActivity::class.java)
        .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)

    companion object {
        fun from(intent: Intent): AppDestination? =
            entries.firstOrNull { intent.action == Intent.ACTION_VIEW && intent.dataString == "imin://${it.host}" }
    }
}

internal data class TodayCapture(val target: CaptureTarget, val needsConfirmation: Boolean) {
    companion object {
        fun make(data: AttendanceData, now: Instant, zone: ZoneId): TodayCapture? {
            val state = TodayState.make(data, now, zone, requiresCheckOutPhoto = true)
            val kind = when {
                state.canHoldToCheckIn -> PhotoKind.checkIn
                state.canHoldToCheckOut -> PhotoKind.checkOut
                else -> return null
            }
            return TodayCapture(
                CaptureTarget(kind, zone.dayKey(now), now, zone, retake = false),
                kind == PhotoKind.checkOut && !state.isNearWorkEnd,
            )
        }
    }
}
