package io.github.duong6003.imhere

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.snapping.rememberSnapFlingBehavior
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.onLongClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.CheckIn
import io.github.duong6003.imhere.core.DayKey
import io.github.duong6003.imhere.core.DayText
import io.github.duong6003.imhere.core.PhotoKind
import io.github.duong6003.imhere.core.StreakRules
import io.github.duong6003.imhere.core.TodayState
import io.github.duong6003.imhere.core.dayKey
import io.github.duong6003.imhere.ui.Companion
import io.github.duong6003.imhere.ui.CompanionMood
import io.github.duong6003.imhere.ui.CompanionView
import io.github.duong6003.imhere.ui.GlassAction
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.LocalVisualMotionPaused
import io.github.duong6003.imhere.ui.ProgressRing
import io.github.duong6003.imhere.ui.Sky
import io.github.duong6003.imhere.ui.SkyText
import io.github.duong6003.imhere.ui.StreakPill
import io.github.duong6003.imhere.ui.dashedFrame
import io.github.duong6003.imhere.ui.holdBorder
import io.github.duong6003.imhere.ui.skyCard
import io.github.duong6003.imhere.ui.skyPill
import java.io.File
import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import kotlin.math.abs

internal const val selfieRatio = 7f / 10f
internal val selfieShape = RoundedCornerShape(32.dp)

@Composable
internal fun TodayScreen(
    data: AttendanceData,
    now: Instant,
    zone: ZoneId,
    photoFile: (String) -> File?,
    companion: Companion,
    onOpenPhoto: (DayKey, PhotoKind) -> Unit,
    onSchedule: () -> Unit,
    onHold: () -> Unit,
    onAction: (TodayState.Action) -> Unit,
) {
    val day = zone.dayKey(now)
    val state = TodayState.make(data, now, zone, requiresCheckOutPhoto = true)
    val entry = data.checkins[day]
    val streak = remember(data, day, zone) { StreakRules.streak(data, now, zone) }
    val best = remember(data, day, zone) { StreakRules.bestStreak(data, now, zone) }
    val frames = remember(data, day, zone) { filmFrames(data, now, zone) }

    BoxWithConstraints(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        val screenHeight = maxHeight
        Column(
            Modifier.widthIn(max = 520.dp).fillMaxWidth().verticalScroll(rememberScrollState())
                .heightIn(min = screenHeight).padding(top = 10.dp, bottom = 14.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.SpaceBetween,
        ) {
            Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp)) {
                FlowRow(
                    Modifier.fillMaxWidth().padding(horizontal = 4.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                    itemVerticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(DayText.long(now, zone), Modifier.weight(1f), style = SkyText.roundedSubheadline)
                    StreakPill(if (streak > 0) "$streak ngày" else "Chưa có streak")
                }
                Spacer(Modifier.height(12.dp))
                WorkdayCard(data, state, entry, now, zone, companion)
                if (state.kind == TodayState.Kind.firstDay) {
                    Text("Giờ vào ${DayText.clock(data.workStartHour, data.workStartMinute)} · Đổi",
                        Modifier.clickable(role = Role.Button, onClick = onSchedule).padding(8.dp),
                        color = LocalSky.current.accentText, style = SkyText.footnote)
                }
            }

            key(day) {
                FilmStrip(frames, data, state, companion, zone, photoFile, onOpenPhoto, onHold)
            }

            Box(Modifier.padding(horizontal = 24.dp), contentAlignment = Alignment.Center) {
                val action = state.action
                if (action != null) {
                    GlassAction(action.title, { onAction(action) })
                } else {
                    val sky = LocalSky.current
                    val delta = entry?.let { StreakRules.minutesFromStart(it.time, data, zone) }
                    val praise = when {
                        state.kind == TodayState.Kind.checkedOut -> "Trọn vẹn một ngày, nghỉ ngơi nhé!"
                        delta == null -> sky.greeting
                        delta < 0 -> "Sớm ${DayText.duration(delta)}, đỉnh quá!"
                        delta == 0 -> "Đúng giờ chuẩn chỉnh!"
                        else -> "Có mặt là được rồi"
                    }
                    val record = if (best > 0) " · Kỷ lục $best ngày" else ""
                    Text("✦  $praise$record", Modifier.skyPill().padding(horizontal = 14.dp, vertical = 8.dp),
                        style = SkyText.roundedFootnote, textAlign = TextAlign.Center)
                }
            }
        }
    }
}

@Composable
private fun WorkdayCard(
    data: AttendanceData,
    state: TodayState,
    entry: CheckIn?,
    now: Instant,
    zone: ZoneId,
    companion: Companion,
) {
    val sky = LocalSky.current
    val local = now.atZone(zone)
    val start = data.workStartHour * 60 + data.workStartMinute
    val end = data.workEndHour * 60 + data.workEndMinute
    val minute = local.hour * 60 + local.minute
    val scheduled = (end - start).coerceAtLeast(1)
    val complete = state.kind == TodayState.Kind.checkedOut
    val hasWork = state.kind != TodayState.Kind.off && state.kind != TodayState.Kind.notWorkDay
    val elapsed = entry?.let { Duration.between(it.time, now).toMinutes().coerceAtLeast(0).toInt() } ?: 0
    val axis = if (complete) 1f else ((minute - start).toFloat() / scheduled).coerceIn(0f, 1f)
    val ring = if (complete) 1f else (elapsed.toFloat() / scheduled).coerceAtMost(1f)
    val status = if (state.kind == TodayState.Kind.late && minute >= end) {
        "Đã qua giờ làm, vẫn kịp trước nửa đêm"
    } else state.status
    val largeText = LocalDensity.current.fontScale >= 1.4f

    Column(Modifier.fillMaxWidth().skyCard(26.dp).background(sky.summaryCardTint, RoundedCornerShape(26.dp))
        .padding(horizontal = 18.dp, vertical = 16.dp), verticalArrangement = Arrangement.spacedBy(13.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(status, Modifier.widthIn(max = if (sky.isDark && minute >= end && entry == null) 200.dp else 320.dp),
                    color = sky.inkSecondary, style = SkyText.footnote, fontWeight = FontWeight.Medium)
                Text(state.bigDisplay, style = if (largeText) SkyText.title else SkyText.clock)
            }
            ProgressRing(ring, Modifier.size(68.dp)) {
                when {
                    complete -> Text("✓", color = sky.accentText, style = SkyText.title2)
                    entry != null -> Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text(DayText.clock(elapsed / 60, elapsed % 60), style = SkyText.roundedFootnote.copy(
                            fontSize = 14.sp, lineHeight = 16.sp, fontWeight = FontWeight.Bold))
                        Text("đã làm", style = SkyText.caption2.copy(fontWeight = FontWeight.Medium))
                    }
                    !hasWork -> Text("☾", color = sky.inkSecondary, style = SkyText.title2)
                    else -> CompanionView(sky, CompanionMood.forWaiting(sky), kind = companion, size = 48.dp,
                        isStatic = LocalVisualMotionPaused.current)
                }
            }
        }
        if (hasWork) {
            Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
                WorkdayTrack(axis, active = entry != null, complete = complete)
                val arrival = entry?.let { DayText.clock(it.time, zone) } ?: DayText.clock(data.workStartHour, data.workStartMinute)
                val departure = entry?.checkOut?.let { "Ra ${DayText.clock(it.time, zone)}" }
                    ?: "Tan ${DayText.clock(data.workEndHour, data.workEndMinute)}"
                val week = StreakRules.weekWorkedMinutes(data, now, now, zone)
                FlowRow(
                    Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalArrangement = Arrangement.spacedBy(3.dp),
                ) {
                    Text("Vào $arrival", color = sky.inkSecondary, style = SkyText.caption)
                    Text("Tuần ${DayText.shortDuration(week)}", style = SkyText.caption, fontWeight = FontWeight.Bold)
                    Text(departure, color = sky.inkSecondary, style = SkyText.caption)
                }
            }
        }
    }
}

@Composable
private fun WorkdayTrack(progress: Float, active: Boolean, complete: Boolean) {
    val sky = LocalSky.current
    Canvas(Modifier.fillMaxWidth().height(13.dp)) {
        val radius = 6.5.dp.toPx()
        val cap = 3.5.dp.toPx()
        val x = radius + (size.width - radius * 2) * progress
        drawLine(sky.track, Offset(cap, center.y), Offset(size.width - cap, center.y), cap * 2, StrokeCap.Round)
        if (active) {
            val brush = Brush.horizontalGradient(listOf(sky.accentLight, sky.accent))
            drawLine(brush, Offset(cap, center.y), Offset(if (complete) size.width - cap else x, center.y),
                cap * 2, StrokeCap.Round)
        }
        if (!complete) {
            drawCircle(sky.dotBorder, radius, Offset(x, center.y))
            drawCircle(if (active) sky.accent else sky.ink, radius - 2.5.dp.toPx(), Offset(x, center.y))
        }
    }
}

@Composable
private fun FilmStrip(
    frames: List<FilmFrame>,
    data: AttendanceData,
    today: TodayState,
    companion: Companion,
    zone: ZoneId,
    photoFile: (String) -> File?,
    onOpenPhoto: (DayKey, PhotoKind) -> Unit,
    onHold: () -> Unit,
) {
    val state = rememberLazyListState(frames.indexOfFirst { it.kind == FilmFrame.Kind.Today })
    val fling = rememberSnapFlingBehavior(state)
    val paused = LocalVisualMotionPaused.current
    val sky = LocalSky.current
    BoxWithConstraints(Modifier.fillMaxWidth()) {
        val cardWidth = minOf(224.dp, maxWidth * .56f)
        LazyRow(
            state = state,
            flingBehavior = fling,
            contentPadding = PaddingValues(horizontal = (maxWidth - cardWidth) / 2, vertical = 37.dp),
            horizontalArrangement = Arrangement.spacedBy(14.dp),
            overscrollEffect = null,
        ) {
            items(frames, key = { it.key }, contentType = { it.kind }) { frame ->
                val entry = data.checkins[frame.key]
                Box(Modifier.width(cardWidth).aspectRatio(selfieRatio).graphicsLayer {
                    val layout = state.layoutInfo
                    val item = layout.visibleItemsInfo.firstOrNull { it.key == frame.key }
                    val middle = (layout.viewportStartOffset + layout.viewportEndOffset) / 2f
                    val depth = if (item == null || item.size == 0) 0f else {
                        ((item.offset + item.size / 2f - middle) / item.size).coerceIn(-1f, 1f)
                    }
                    if (!paused) {
                        scaleX = 1f - abs(depth) * .16f
                        scaleY = scaleX
                        rotationY = -depth * 14f
                        cameraDistance = 16.dp.toPx()
                    }
                    alpha = 1f - abs(depth) * .28f
                }, contentAlignment = Alignment.Center) {
                    when (frame.kind) {
                        FilmFrame.Kind.Today -> TodayPhotoCard(today, entry, companion, zone, photoFile, onHold,
                            if (entry == null) null else ({ onOpenPhoto(frame.key, PhotoKind.checkIn) }))
                        FilmFrame.Kind.Photo -> if (entry != null) {
                            val arrival = DayText.clock(entry.time, zone)
                            val departure = entry.checkOut?.let { DayText.clock(it.time, zone) }
                            FilmPhotoStack(entry, photoFile, Modifier.fillMaxSize().clickable(role = Role.Button) {
                                onOpenPhoto(frame.key, PhotoKind.checkIn)
                            }) {
                                PhotoLabel(frame.label, Modifier.align(Alignment.BottomCenter),
                                    departure?.let { "$arrival → $it" } ?: "Có mặt $arrival")
                            }
                        }
                        FilmFrame.Kind.Off -> RestFrame(frame.label)
                        FilmFrame.Kind.Missed -> Box(
                            Modifier.fillMaxSize().border(1.5.dp, sky.ink.copy(alpha = .20f), selfieShape),
                            contentAlignment = Alignment.Center,
                        ) {
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text("Vắng", style = SkyText.title3)
                                Text(frame.label, style = SkyText.footnote)
                            }
                        }
                        FilmFrame.Kind.Next -> Box(
                            Modifier.fillMaxSize().dashedFrame(sky.ink.copy(alpha = .18f), 32.dp)
                                .semantics { hideFromAccessibility() },
                            contentAlignment = Alignment.Center,
                        ) { Text(frame.label, color = sky.ink.copy(alpha = .45f), style = SkyText.title3) }
                    }
                }
            }
        }
    }
}

@Composable
private fun RestFrame(label: String) {
    Column(Modifier.fillMaxSize().skyCard(32.dp), horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterVertically)) {
        Text("☾", style = SkyText.largeTitle)
        Text("Nghỉ", style = SkyText.title2)
        Text(label, style = SkyText.footnote)
    }
}

@Composable
private fun FilmPhotoStack(
    entry: CheckIn,
    photoFile: (String) -> File?,
    modifier: Modifier = Modifier,
    label: @Composable BoxScope.() -> Unit,
) {
    val paused = LocalVisualMotionPaused.current
    Box(modifier) {
        entry.checkOut?.photoFile?.let { out ->
            val back = rememberStoredPhoto(photoFile(out), sampleSize = 2)
            if (back != null) {
                Image(back, null, Modifier.matchParentSize().graphicsLayer {
                    translationX = (if (paused) 6.dp else 10.dp).toPx()
                    translationY = if (paused) 0f else -6.dp.toPx()
                    rotationZ = if (paused) 0f else 7f
                    scaleX = .94f
                    scaleY = .94f
                }.clip(selfieShape), contentScale = ContentScale.Crop)
            }
        }
        val front = rememberStoredPhoto(photoFile(entry.photoFile), sampleSize = 2)
        Box(Modifier.matchParentSize().shadow(12.dp, selfieShape).clip(selfieShape).background(LocalSky.current.viewfinderBottom),
            contentAlignment = Alignment.Center) {
            if (front != null) Image(front, "Ảnh có mặt", Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
            else Text("Không có ảnh", color = Sky.onPhoto, style = SkyText.footnote)
            label()
        }
    }
}

@Composable
private fun TodayPhotoCard(
    state: TodayState,
    entry: CheckIn?,
    companion: Companion,
    zone: ZoneId,
    photoFile: (String) -> File?,
    onHold: () -> Unit,
    onOpen: (() -> Unit)?,
) {
    val sky = LocalSky.current
    val paused = LocalVisualMotionPaused.current
    val holdLabel = if (state.canHoldToCheckOut) "Ra về" else "Có mặt"
    val activate by rememberUpdatedState(onHold)
    val open by rememberUpdatedState(onOpen)
    val haptics = LocalHapticFeedback.current
    var holding by remember { mutableStateOf(false) }
    val progress by animateFloatAsState(if (holding) 1f else 0f, tween(if (holding) 1000 else 150, easing = LinearEasing))
    val gesture = if (state.canHold) {
        Modifier.semantics(mergeDescendants = true) {
            role = Role.Button
            if (onOpen == null) {
                onClick(holdLabel) {
                    activate()
                    true
                }
            } else {
                onClick("Xem ảnh hôm nay") {
                    open?.invoke()
                    true
                }
                onLongClick(holdLabel) {
                    activate()
                    true
                }
            }
        }.pointerInput(haptics, state.kind) {
            awaitEachGesture {
                awaitFirstDown()
                holding = true
                try {
                    val completed = withTimeoutOrNull(1_000L) {
                        waitForUpOrCancellation()?.let { up ->
                            open?.let {
                                up.consume()
                                it()
                            }
                        }
                        false
                    } == null
                    if (completed) {
                        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                        activate()
                        waitForUpOrCancellation()?.consume()
                    }
                } finally {
                    holding = false
                }
            }
        }
    } else if (onOpen != null) {
        Modifier.clickable(onClickLabel = "Xem ảnh hôm nay", role = Role.Button, onClick = onOpen)
    } else Modifier

    Box(Modifier.fillMaxSize().then(gesture).graphicsLayer {
        val scale = if (holding && !paused) .96f else 1f
        scaleX = scale
        scaleY = scale
    }.holdBorder(sky.accent, 32.dp) { progress }, contentAlignment = Alignment.Center) {
        when {
            state.kind == TodayState.Kind.off -> RestFrame("Hôm nay")
            entry != null -> {
                FilmPhotoStack(entry, photoFile, Modifier.fillMaxSize()) {
                    val checkout = entry.checkOut
                    when {
                        state.canHoldToCheckOut && state.isNearWorkEnd -> Text("Giữ để ra về",
                            Modifier.align(Alignment.BottomCenter).padding(bottom = 14.dp)
                                .background(Color.Black.copy(alpha = .5f), CircleShape)
                                .border(1.dp, Color.White.copy(alpha = .3f), CircleShape)
                                .padding(horizontal = 14.dp, vertical = 8.dp),
                            color = Sky.onPhoto, style = SkyText.roundedFootnote)
                        state.canHoldToCheckOut -> PhotoLabel("Hôm nay", Modifier.align(Alignment.BottomCenter),
                            "Giữ để ra về khi tan làm")
                        checkout != null -> PhotoLabel(
                            "${DayText.clock(entry.time, zone)} → ${DayText.clock(checkout.time, zone)}",
                            Modifier.align(Alignment.BottomCenter), if (checkout.photoFile != null) "Hôm nay · 2 ảnh" else "Hôm nay",
                        )
                    }
                }
                CompanionView(sky, CompanionMood.Happy, Modifier.align(Alignment.TopEnd).offset((-18).dp, (-35).dp),
                    kind = companion, size = 52.dp, isPerched = true, isStatic = paused)
            }
            else -> {
                val nonWorkDay = state.kind == TodayState.Kind.notWorkDay
                val finder = when {
                    nonWorkDay -> Modifier.skyCard(32.dp)
                    sky.isDark -> Modifier.background(sky.viewfinderGlass, selfieShape).border(1.dp, sky.viewfinderBorder, selfieShape)
                    else -> Modifier.drawWithCache {
                        val gradient = Brush.radialGradient(
                            listOf(sky.viewfinderTop, sky.viewfinderBottom),
                            center = Offset(size.width / 2, 0f), radius = size.height,
                        )
                        onDrawBehind { drawRect(gradient) }
                    }
                }
                val ink = if (nonWorkDay) sky.ink else Sky.viewfinderInk
                Box(Modifier.fillMaxSize().clip(selfieShape).then(finder), contentAlignment = Alignment.Center) {
                    ViewfinderCorners(ink.copy(alpha = .35f))
                    Text(if (nonWorkDay) "Giữ nếu hôm nay có làm" else "Giữ để có mặt",
                        Modifier.padding(20.dp), color = ink, style = SkyText.title3,
                        fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
                }
            }
        }
    }
}

@Composable
internal fun PhotoLabel(title: String, modifier: Modifier = Modifier, subtitle: String? = null) {
    Column(
        modifier.fillMaxWidth().background(Brush.verticalGradient(listOf(Color.Transparent, Color.Black.copy(alpha = 0.85f))))
            .padding(start = 18.dp, end = 18.dp, top = 22.dp, bottom = 16.dp),
    ) {
        Text(title, color = Color.White, style = SkyText.roundedSubheadline)
        if (subtitle != null) Text(subtitle, color = Color.White, style = SkyText.footnote)
    }
}

@Composable
internal fun ViewfinderCorners(color: Color, inset: Dp = 22.dp, stroke: Dp = 3.dp) {
    Canvas(Modifier.fillMaxSize().padding(inset)) {
        val length = 22.dp.toPx().coerceAtMost(size.minDimension / 4)
        val width = stroke.toPx()
        for (horizontal in 0..1) {
            for (vertical in 0..1) {
                val x = size.width * horizontal
                val y = size.height * vertical
                drawLine(color, Offset(x, y), Offset(x + length * (1 - 2 * horizontal), y), width, StrokeCap.Round)
                drawLine(color, Offset(x, y), Offset(x, y + length * (1 - 2 * vertical)), width, StrokeCap.Round)
            }
        }
    }
}
