package io.github.duong6003.imhere

import android.content.ClipData
import android.content.Intent
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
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
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.DayKey
import io.github.duong6003.imhere.core.DayText
import io.github.duong6003.imhere.core.PhotoKind
import io.github.duong6003.imhere.core.StreakRules
import io.github.duong6003.imhere.core.TodayState
import io.github.duong6003.imhere.core.date
import io.github.duong6003.imhere.ui.GlassAction
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.LocalVisualMotionPaused
import io.github.duong6003.imhere.ui.Sky
import io.github.duong6003.imhere.ui.SkyText
import java.io.File
import java.time.ZoneId
import kotlin.math.abs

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
) {
    val sky = LocalSky.current
    val context = LocalContext.current
    val entry = data.checkins[day]
    val checkout = entry?.checkOut
    val outName = checkout?.photoFile
    val showingOut = selectedPhoto == PhotoKind.checkOut && outName != null
    val file = (if (showingOut) outName else entry?.photoFile)?.let(photoFile)
    val title = zone.date(day)?.let { DayText.long(it, zone) } ?: day
    val paused = LocalVisualMotionPaused.current
    val flip = rememberUpdatedState { onSelectPhoto(if (showingOut) PhotoKind.checkIn else PhotoKind.checkOut) }

    BoxWithConstraints(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        val frameWidth = minOf(maxWidth - 56.dp, (maxHeight - 220.dp).coerceAtLeast(140.dp) * selfieRatio, 350.dp)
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
                if (file != null) {
                    GlassAction("↑", {
                        val uri = FileProvider.getUriForFile(context, "${context.packageName}.photos", file)
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            type = "image/jpeg"
                            putExtra(Intent.EXTRA_STREAM, uri)
                            clipData = ClipData.newUri(context.contentResolver, "Ảnh chấm công", uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        context.startActivity(Intent.createChooser(intent, "Chia sẻ ảnh"))
                    }, Modifier.semantics { contentDescription = "Chia sẻ ảnh" })
                }
                GlassAction("×", onClose, Modifier.semantics { contentDescription = "Đóng" })
            }

            if (entry != null && frameWidth > 0.dp) {
                val arrival = DayText.clock(entry.time, zone)
                val departure = checkout?.let { DayText.clock(it.time, zone) } ?: "—"
                val label = if (showingOut) "Ra $departure" else "Vào $arrival"
                val gesture = if (outName == null) Modifier else {
                    Modifier.clickable(role = Role.Button, onClickLabel = "Ảnh tiếp") { flip.value() }
                        .pointerInput(Unit) {
                            var drag = 0f
                            detectHorizontalDragGestures(
                                onDragStart = { drag = 0f },
                                onDragEnd = { if (abs(drag) >= 36.dp.toPx()) flip.value() },
                            ) { _, amount -> drag += amount }
                        }
                }
                Box(Modifier.width(frameWidth).aspectRatio(selfieRatio).then(gesture)) {
                    if (outName != null) {
                        val back = rememberStoredPhoto(photoFile(if (showingOut) entry.photoFile else outName), sampleSize = 2)
                        if (back != null) {
                            Image(back, null, Modifier.matchParentSize().graphicsLayer {
                                translationX = 10.dp.toPx()
                                translationY = if (paused) 0f else -6.dp.toPx()
                                rotationZ = if (paused) 0f else 5f
                                scaleX = .95f
                                scaleY = .95f
                            }.clip(selfieShape), contentScale = ContentScale.Crop)
                        }
                    }
                    val photo = rememberStoredPhoto(file)
                    Box(Modifier.matchParentSize().shadow(12.dp, selfieShape).clip(selfieShape)
                        .background(sky.viewfinderBottom), contentAlignment = Alignment.Center) {
                        if (photo != null) Image(photo, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
                        else Text("Không có ảnh", color = Sky.onPhoto, style = SkyText.footnote)
                        PhotoLabel(label, Modifier.align(Alignment.BottomCenter))
                    }
                }
                if (outName != null) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Box(Modifier.size(7.dp).background(if (showingOut) sky.track else sky.ink, CircleShape))
                        Box(Modifier.size(7.dp).background(if (showingOut) sky.ink else sky.track, CircleShape))
                    }
                }
                val duration = StreakRules.workedMinutes(entry)?.let { " · ${DayText.duration(it)}" }.orEmpty()
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("$arrival → $departure$duration", style = SkyText.title2, textAlign = TextAlign.Center)
                    val note = TodayState.arrival(StreakRules.minutesFromStart(entry.time, data, zone))
                    val incomplete = if (day < todayKey && outName == null) " · Chưa chụp ra về" else ""
                    Text("Có mặt $note$incomplete", color = sky.inkSecondary, style = SkyText.subheadline,
                        textAlign = TextAlign.Center)
                }
                if (day == todayKey) {
                    GlassAction(if (showingOut) "Chụp lại ảnh ra" else "Chụp lại ảnh vào",
                        { onRetake(if (showingOut) PhotoKind.checkOut else PhotoKind.checkIn) })
                }
            }
        }
    }
}
