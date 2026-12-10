package io.github.duong6003.imhere.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.Dp
import io.github.duong6003.imhere.R
import io.github.duong6003.imhere.core.CheckIn
import io.github.duong6003.imhere.core.DayKey
import io.github.duong6003.imhere.core.DayText
import io.github.duong6003.imhere.core.HalfDayStatus
import java.time.ZoneId

internal val HalfDayStatus.label: String
    get() = when (this) {
        HalfDayStatus.missingOut -> "chưa chụp ra về"
        HalfDayStatus.missingIn -> "thiếu giờ vào"
    }

@Composable
internal fun HalfDayBadge(status: HalfDayStatus, diameter: Dp, iconSize: Dp, modifier: Modifier) {
    Box(modifier.size(diameter).background(Sky.photoScrim.copy(alpha = .6f), CircleShape),
        contentAlignment = Alignment.Center) {
        HalfDayIcon(status, Sky.onPhoto, Modifier.size(iconSize))
    }
}

@Composable
internal fun HalfDayIcon(status: HalfDayStatus, color: Color, modifier: Modifier) {
    // The vector fills the right half. Mirror it for the arrival-only mark.
    Icon(painterResource(R.drawable.ic_incomplete), null,
        modifier.graphicsLayer { scaleX = if (status == HalfDayStatus.missingOut) -1f else 1f },
        tint = color)
}

internal fun CheckIn.photoAccessibilityDetails(
    day: DayKey,
    today: DayKey,
    zone: ZoneId,
    worked: String? = null,
): String {
    val arrival = arrivalTime?.let { DayText.clock(it, zone) } ?: "—"
    val departure = checkOut?.let { DayText.clock(it.time, zone) } ?: "—"
    return when (halfDayStatus) {
        HalfDayStatus.missingIn -> "nửa ngày, ${HalfDayStatus.missingIn.label}, ra $departure"
        HalfDayStatus.missingOut -> when {
            day < today -> "nửa ngày, vào $arrival, ${HalfDayStatus.missingOut.label}"
            day == today -> "vào $arrival, đang làm"
            else -> "vào $arrival"
        }
        null -> "vào $arrival, ra $departure, " + (worked?.let { "làm $it" } ?: "2 ảnh")
    }
}
