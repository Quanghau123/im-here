package io.github.duong6003.imhere

import android.content.ClipData
import android.content.Intent
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.input.pointer.util.addPointerInputChange
import androidx.compose.animation.core.VectorConverter
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.zIndex
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.DayKey
import io.github.duong6003.imhere.core.DayText
import io.github.duong6003.imhere.core.HalfDayStatus
import io.github.duong6003.imhere.core.PhotoKind
import io.github.duong6003.imhere.core.StreakRules
import io.github.duong6003.imhere.core.TodayState
import io.github.duong6003.imhere.core.date
import io.github.duong6003.imhere.ui.GlassAction
import io.github.duong6003.imhere.ui.HalfDayIcon
import io.github.duong6003.imhere.ui.label
import io.github.duong6003.imhere.ui.photoAccessibilityDetails
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.LocalReduceMotion
import io.github.duong6003.imhere.ui.LocalMediaRevision
import io.github.duong6003.imhere.ui.Motion
import io.github.duong6003.imhere.ui.motionClick
import io.github.duong6003.imhere.ui.photoBounds
import io.github.duong6003.imhere.ui.Sky
import io.github.duong6003.imhere.ui.SkyText
import java.io.File
import java.time.ZoneId
import kotlin.math.roundToInt
import kotlin.math.abs
import kotlinx.coroutines.launch
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

internal class PhotoFileProvider : FileProvider()

@Composable
internal fun DayDetailScreen(
    data: AttendanceData,
    day: DayKey,
    todayKey: DayKey,
    zone: ZoneId,
    selectedPhoto: PhotoKind,
    photoFile: (String) -> File?,
    onSelectPhoto: (PhotoKind) -> Unit,
    onClose: () -> Unit,
    onRetake: (PhotoKind) -> Unit,
    active: Boolean = true,
) {
    val sky = LocalSky.current
    val context = LocalContext.current
    val entry = data.checkins[day]
    val checkout = entry?.checkOut
    val outName = checkout?.photoFile
    val halfDay = entry?.halfDayStatus
    val hasTwoPhotos = entry != null && halfDay == null
    val showingOut = halfDay == HalfDayStatus.missingIn || (selectedPhoto == PhotoKind.checkOut && hasTwoPhotos)
    val file = (if (showingOut) outName else entry?.photoFile)?.let(photoFile)
    val videoPath = (if (showingOut) checkout?.videoFile else entry?.videoFile)?.let(photoFile)
    val revision = LocalMediaRevision.current
    val availableVideo by produceState<File?>(null, videoPath, revision) {
        value = withContext(Dispatchers.IO) { videoPath?.takeIf { it.isFile } }
    }
    val video = availableVideo?.takeIf { it == videoPath }
    val title = zone.date(day)?.let { DayText.long(it, zone) } ?: day

    BoxWithConstraints(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        val frameWidth = minOf(maxWidth - 64.dp, (maxHeight - 220.dp).coerceAtLeast(140.dp) * selfieRatio, 350.dp)
        val photoPixels = with(LocalDensity.current) { (frameWidth.toPx() / selfieRatio).roundToInt().coerceIn(1, 1600) }
        val photo = rememberStoredPhoto(file, maxDimension = photoPixels)
        Column(
            Modifier.widthIn(max = 480.dp).fillMaxWidth().verticalScroll(rememberScrollState()).padding(16.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Row(
                Modifier.fillMaxWidth().padding(horizontal = 4.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(title, Modifier.weight(1f).semantics { heading() }, style = SkyText.headline)
                val shareFile = video ?: file?.takeIf { photo != null }
                if (shareFile != null) {
                    val type = if (video != null) "video" else "ảnh"
                    val shareLabel = "Chia sẻ $type"
                    GlassAction(shareLabel, {
                        val uri = FileProvider.getUriForFile(context, "${context.packageName}.photos", shareFile)
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            this.type = if (video != null) "video/mp4" else "image/jpeg"
                            putExtra(Intent.EXTRA_STREAM, uri)
                            clipData = ClipData.newUri(context.contentResolver, "Tệp chấm công", uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        context.startActivity(Intent.createChooser(intent, shareLabel))
                    }, icon = R.drawable.ic_share, iconOnly = true)
                }
                GlassAction("Đóng", onClose, icon = R.drawable.ic_close, iconOnly = true)
            }

            if (entry != null && frameWidth > 0.dp) {
                val arrival = entry.arrivalTime?.let { DayText.clock(it, zone) } ?: "—"
                val departure = checkout?.takeUnless { halfDay == HalfDayStatus.missingOut }
                    ?.let { DayText.clock(it.time, zone) } ?: "—"
                key(day, LocalReduceMotion.current) {
                    DetailPhotoStack(
                        day, showingOut, hasTwoPhotos,
                        rememberStoredPhoto(entry.photoFile.takeUnless { halfDay == HalfDayStatus.missingIn }
                            ?.let(photoFile), maxDimension = photoPixels),
                        rememberStoredPhoto(outName?.let(photoFile), maxDimension = photoPixels),
                        arrival, departure, Modifier.width(frameWidth).aspectRatio(selfieRatio),
                        video = video, active = active,
                        onFlip = { onSelectPhoto(if (showingOut) PhotoKind.checkIn else PhotoKind.checkOut) },
                    )
                }
                if (hasTwoPhotos) {
                    Row(Modifier.semantics { hideFromAccessibility() }, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Box(Modifier.size(7.dp).background(if (showingOut) sky.track else sky.ink, CircleShape))
                        Box(Modifier.size(7.dp).background(if (showingOut) sky.ink else sky.track, CircleShape))
                    }
                }
                val shape = RoundedCornerShape(22.dp)
                val duration = if (hasTwoPhotos) StreakRules.workedMinutes(entry)?.let(DayText::duration) else null
                val note = entry.arrivalTime?.let { TodayState.arrival(StreakRules.minutesFromStart(it, data, zone)) }
                val status = halfDay?.takeIf { day < todayKey || it == HalfDayStatus.missingIn }
                val label = entry.photoAccessibilityDetails(day, todayKey, zone, duration)
                    .replaceFirstChar { it.uppercaseChar() } + (note?.let { ", có mặt $it" } ?: "")
                Column(
                    Modifier.fillMaxWidth().background(sky.surface, shape).border(1.dp, sky.softCardBorder, shape)
                        .padding(horizontal = 18.dp, vertical = 14.dp)
                        .clearAndSetSemantics { contentDescription = label },
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    TimeRange(arrival, departure, SkyText.title2)
                    if (duration != null) Text(duration, color = Sky.onPhoto, style = SkyText.roundedSubheadline)
                    if (note != null) {
                        Text("Có mặt $note", color = Sky.onPhotoSecondary, style = SkyText.footnote,
                            textAlign = TextAlign.Center)
                    }
                    if (status != null) {
                        Row(horizontalArrangement = Arrangement.spacedBy(5.dp),
                            verticalAlignment = Alignment.CenterVertically) {
                            val iconSize = with(LocalDensity.current) { 12.sp.toDp() }
                            HalfDayIcon(status, Sky.onPhotoSecondary, Modifier.size(iconSize))
                            Text("Nửa ngày · ${status.label}", color = Sky.onPhotoSecondary,
                                style = SkyText.footnote, fontWeight = FontWeight.Medium, textAlign = TextAlign.Center)
                        }
                    }
                }
                if (day == todayKey && (if (showingOut) outName != null else entry.photoFile.isNotEmpty())) {
                    GlassAction(if (showingOut) "Chụp lại ảnh ra" else "Chụp lại ảnh vào",
                        { onRetake(if (showingOut) PhotoKind.checkOut else PhotoKind.checkIn) })
                }
            }
        }
    }
}


internal fun shouldFlip(dragDp: Float, velocityDp: Float, reduced: Boolean): Boolean =
    abs(dragDp) > (if (reduced) 40 else 100) || abs(velocityDp) > (if (reduced) 300 else 600)

internal fun flipRotation(dragDp: Float): Float = (dragDp / 20f).coerceIn(-12f, 12f)

@Composable
private fun DetailPhotoStack(
    day: DayKey,
    showingOut: Boolean,
    hasTwoPhotos: Boolean,
    arrival: ImageBitmap?,
    departure: ImageBitmap?,
    arrivalTime: String,
    departureTime: String,
    modifier: Modifier,
    video: File?,
    active: Boolean,
    onFlip: () -> Unit,
) {
    val reduced = LocalReduceMotion.current
    val density = LocalDensity.current.density
    val haptic = LocalHapticFeedback.current
    val flip by rememberUpdatedState(onFlip)
    val scope = rememberCoroutineScope()
    var drag by remember { mutableStateOf(Offset.Zero) }
    var movingCard by remember { mutableStateOf<Boolean?>(null) }
    val travel = remember { Animatable(Offset.Zero, Offset.VectorConverter) }
    val isOut by rememberUpdatedState(showingOut)

    fun settle(direction: Float?) {
        if (movingCard != null) return
        if (reduced) {
            drag = Offset.Zero
            if (direction != null) {
                flip()
                haptic.performHapticFeedback(HapticFeedbackType.ContextClick)
            }
            return
        }
        movingCard = isOut
        scope.launch {
            travel.snapTo(drag)
            drag = Offset.Zero
            if (direction == null) {
                travel.animateTo(Offset.Zero, Motion.spring(350, .15f))
            } else {
                travel.animateTo(Offset(direction * 360f, travel.value.y * .35f), Motion.spring(350))
                flip()
                haptic.performHapticFeedback(HapticFeedbackType.ContextClick)
                travel.animateTo(Offset.Zero, Motion.spring(500, .15f))
            }
            movingCard = null
        }
    }

    val gesture = if (!hasTwoPhotos) Modifier else Modifier
        .motionClick(label = "Ảnh tiếp") { settle(-1f) }
        .pointerInput(density) {
            val velocity = VelocityTracker()
            var start = Offset.Zero
            detectDragGestures(
                orientationLock = Orientation.Horizontal,
                onDragStart = { down, _, _ ->
                    start = down.position
                    velocity.resetTracking()
                    velocity.addPointerInputChange(down)
                },
                onDragEnd = { release ->
                    if (movingCard == null) {
                        velocity.addPointerInputChange(release)
                        val speed = velocity.calculateVelocity().x / density
                        val sign = if (drag.x == 0f) speed else drag.x
                        settle(if (shouldFlip(drag.x, speed, reduced)) if (sign < 0f) -1f else 1f else null)
                    }
                },
                onDragCancel = { if (drag != Offset.Zero) settle(null) },
            ) { change, _ ->
                if (movingCard == null) {
                    velocity.addPointerInputChange(change)
                    drag = (change.position - start) / density
                }
            }
        }
    Box(modifier.photoBounds(day, selfieShape).then(gesture).semantics(mergeDescendants = true) {
        val index = if (!hasTwoPhotos) "" else if (showingOut) " 2 trên 2" else " 1 trên 2"
        contentDescription = (if (video == null) "Ảnh" else "Video") + index
    }) {
        if (reduced) {
            AnimatedContent(showingOut, Modifier.matchParentSize(), transitionSpec = {
                val fade = tween<Float>(250, easing = Motion.easeInOut)
                fadeIn(fade) togetherWith fadeOut(fade)
            }, label = "Đổi ảnh") { out ->
                DetailPhoto(if (out) departure else arrival, if (out) "Ra $departureTime" else "Vào $arrivalTime",
                    Modifier.fillMaxSize(), video?.takeIf { out == showingOut && active })
            }
        } else {
            for (out in if (hasTwoPhotos) listOf(false, true) else listOf(showingOut)) {
                val top = showingOut == out
                val backStyle = if (top) Modifier else Modifier.semantics { hideFromAccessibility() }
                DetailPhoto(
                    if (out) departure else arrival,
                    if (top) if (out) "Ra $departureTime" else "Vào $arrivalTime" else null,
                    Modifier.matchParentSize().zIndex(if (top) 1f else 0f).then(backStyle).graphicsLayer {
                        val offset = when {
                            movingCard == out -> travel.value
                            top && movingCard == null -> drag
                            else -> Offset.Zero
                        }
                        translationX = (offset.x + if (top) 0f else 10f).dp.toPx()
                        translationY = (offset.y + if (top) 0f else -6f).dp.toPx()
                        rotationZ = if (top) flipRotation(offset.x) else 5f + flipRotation(offset.x) * .4f
                        scaleX = if (top) 1f else .95f
                        scaleY = scaleX
                    },
                    video?.takeIf { top && active },
                )
            }
        }
    }
}

@Composable
private fun DetailPhoto(image: ImageBitmap?, label: String?, modifier: Modifier, video: File?) {
    Box(modifier.shadow(12.dp, selfieShape).clip(selfieShape).background(LocalSky.current.viewfinderBottom),
        contentAlignment = Alignment.Center) {
        if (image != null) Image(image, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
        else Text("Không có ảnh", color = Sky.onPhoto, style = SkyText.footnote)
        if (video != null) SelfieVideoPlayback(video, active = true)
        if (label != null) PhotoLabel(label, Modifier.align(Alignment.BottomCenter))
    }
}
