package io.github.duong6003.imhere

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.slideInVertically
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.content.edit
import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.CarePrompt
import io.github.duong6003.imhere.core.dayKey
import io.github.duong6003.imhere.ui.Companion
import io.github.duong6003.imhere.ui.CompanionMood
import io.github.duong6003.imhere.ui.CompanionView
import io.github.duong6003.imhere.ui.LocalReduceMotion
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.Motion
import io.github.duong6003.imhere.ui.SkyText
import io.github.duong6003.imhere.ui.motionClick
import io.github.duong6003.imhere.ui.skyCard
import java.time.Instant
import java.time.ZoneId

internal const val CARE_DISMISSED_KEY = "dismissedCareDayKeys"

@Composable
internal fun TodayCarePrompt(data: AttendanceData, now: Instant, zone: ZoneId, companion: Companion) {
    val context = LocalContext.current
    val prefs = (context.applicationContext as ImHereApplication).visualPreferences
    var dismissed by remember(prefs) { mutableStateOf(prefs.getString(CARE_DISMISSED_KEY, "").orEmpty()) }
    val day = zone.dayKey(now)
    val care = remember(data, dismissed, day, zone) { CarePrompt.make(data, CarePrompt.dismissedKeys(dismissed), now, zone) }
    var previous by remember { mutableStateOf(care) }
    SideEffect { if (care != null) previous = care }
    fun save(value: String) {
        dismissed = value
        prefs.edit { putString(CARE_DISMISSED_KEY, value) }
    }
    LaunchedEffect(day, zone) {
        val recent = CarePrompt.recentDismissedKeys(dismissed, now, zone).joinToString(",")
        if (recent != dismissed) save(recent)
    }
    val reduced = LocalReduceMotion.current
    val haptic = LocalHapticFeedback.current
    AnimatedVisibility(
        visible = care != null,
        enter = if (reduced) fadeIn(tween(200)) else fadeIn(Motion.spring(300)) +
            slideInVertically(Motion.spring(300)) { -it / 3 } + expandVertically(Motion.spring(300), expandFrom = Alignment.Top),
        exit = if (reduced) fadeOut(tween(200)) else fadeOut(Motion.spring(300)) +
            shrinkVertically(Motion.spring(300), shrinkTowards = Alignment.Top),
    ) {
        (care ?: previous)?.let { shown ->
            GentleCarePill(shown, companion, care != null) {
                save(CarePrompt.dismiss(shown.dayKey, dismissed, now, zone))
                haptic.performHapticFeedback(HapticFeedbackType.SegmentTick)
            }
        }
    }
}

@Composable
private fun GentleCarePill(prompt: CarePrompt, companion: Companion, enabled: Boolean, onDismiss: () -> Unit) {
    val sky = LocalSky.current
    val fontScale = LocalDensity.current.fontScale
    Row(
        Modifier.padding(top = 10.dp).fillMaxWidth().skyCard(20.dp).padding(start = 14.dp, end = 4.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = if (fontScale >= 1.4f) Alignment.Top else Alignment.CenterVertically,
    ) {
        if (fontScale < 1.8f) {
            Box(Modifier.width(26.dp).padding(top = if (fontScale >= 1.4f) 10.dp else 0.dp)
                .semantics { hideFromAccessibility() }, contentAlignment = Alignment.Center) {
                if (companion != Companion.Off) {
                    CompanionView(sky, CompanionMood.Waiting, kind = companion, size = 26.dp, isStatic = true)
                } else {
                    val icon = if (prompt.kind == CarePrompt.Kind.Missed) R.drawable.ic_sky_dawn else R.drawable.ic_sky_night
                    Icon(painterResource(icon), null, Modifier.size(16.dp), tint = sky.inkSecondary)
                }
            }
        }
        Text(prompt.message, Modifier.weight(1f).padding(vertical = 10.dp), color = sky.ink,
            style = SkyText.footnote, fontWeight = FontWeight.Medium, maxLines = if (fontScale >= 1.4f) Int.MAX_VALUE else 2)
        Box(Modifier.size(48.dp).motionClick(enabled, "Không hiện lại cho ngày này", onDismiss)
            .semantics { contentDescription = "Ẩn lời hỏi thăm" },
            contentAlignment = Alignment.Center) {
            Icon(painterResource(R.drawable.ic_close), null, Modifier.size(14.dp), tint = sky.inkSecondary)
        }
    }
}
