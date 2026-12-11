package io.github.duong6003.imhere

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.DayKey
import io.github.duong6003.imhere.core.DayText
import io.github.duong6003.imhere.core.HalfDayStatus
import io.github.duong6003.imhere.core.PiPCorner
import io.github.duong6003.imhere.core.HistoryDay
import io.github.duong6003.imhere.core.HistoryDay.Kind
import io.github.duong6003.imhere.core.HistoryMonth
import io.github.duong6003.imhere.core.HistoryPlan
import io.github.duong6003.imhere.core.HistorySummary
import io.github.duong6003.imhere.core.StreakFlameState
import io.github.duong6003.imhere.core.StreakRules
import io.github.duong6003.imhere.core.date
import io.github.duong6003.imhere.core.dayKey
import io.github.duong6003.imhere.ui.Companion
import io.github.duong6003.imhere.ui.CompanionMood
import io.github.duong6003.imhere.ui.CompanionView
import io.github.duong6003.imhere.ui.HalfDayBadge
import io.github.duong6003.imhere.ui.HalfDayIcon
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.LocalReduceMotion
import io.github.duong6003.imhere.ui.NumericText
import io.github.duong6003.imhere.ui.motionClick
import io.github.duong6003.imhere.ui.photoBounds
import io.github.duong6003.imhere.ui.ProgressRing
import io.github.duong6003.imhere.ui.SkyText
import io.github.duong6003.imhere.ui.StreakPill
import io.github.duong6003.imhere.ui.dashedFrame
import io.github.duong6003.imhere.ui.label
import io.github.duong6003.imhere.ui.photoAccessibilityDetails
import io.github.duong6003.imhere.ui.LocalFloatingTabSpace
import io.github.duong6003.imhere.ui.skyCard
import java.io.File
import java.time.Instant
import java.time.ZoneId
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private data class HistorySnapshot(
    val summary: HistorySummary,
    val months: List<HistoryMonth>,
    val streak: Int,
    val flame: StreakFlameState,
    val best: Int,
)

@Composable
internal fun HistoryScreen(
    data: AttendanceData,
    now: Instant,
    zone: ZoneId,
    photoFile: (String) -> File?,
    companion: Companion,
    onSelect: (DayKey) -> Unit,
) {
    val todayKey = zone.dayKey(now)
    var plan by remember(data, todayKey, zone) { mutableStateOf<HistorySnapshot?>(null) }
    LaunchedEffect(data, todayKey, zone) {
        plan = withContext(Dispatchers.Default) {
            HistorySnapshot(
                HistoryPlan.summary(data, now, zone), HistoryPlan.months(data, now, zone),
                StreakRules.streak(data, now, zone), StreakRules.flameState(data, now, zone),
                StreakRules.bestStreak(data, now, zone),
            )
        }
    }
    val history = plan

    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        LazyColumn(
            modifier = Modifier.widthIn(max = 520.dp).fillMaxWidth().padding(horizontal = 16.dp),
            contentPadding = PaddingValues(top = 12.dp, bottom = LocalFloatingTabSpace.current + 16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            item(key = "header", contentType = "header") {
                FlowRow(
                    Modifier.fillMaxWidth().padding(horizontal = 4.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                    itemVerticalAlignment = Alignment.CenterVertically,
                ) {
                    Text("Lịch sử", Modifier.semantics { heading() }, style = SkyText.largeTitle)
                    if (history != null) {
                        StreakPill(history.streak, history.flame, best = history.best)
                    }
                }
            }
            if (history != null) {
                item(key = "summary", contentType = "summary") { MonthSummaryCard(history.summary) }
                if (history.months.isEmpty()) {
                    item(key = "empty", contentType = "empty") { Text("Lần có mặt đầu tiên sẽ hiện ở đây.", Modifier.padding(horizontal = 4.dp)) }
                }
                items(history.months, key = { it.month.toString() }, contentType = { "month" }) { month ->
                    MonthGrid(month, todayKey, zone, photoFile, companion, onSelect)
                }
            }
        }
    }
}

@Composable
private fun MonthSummaryCard(summary: HistorySummary) {
    val (present, required) = summary.attendance
    val arrival = summary.averageArrival?.let { DayText.clock(it.hour, it.minute) } ?: "—"
    val worked = summary.averageWorkedMinutes?.let { DayText.clock(it / 60, it % 60) } ?: "—"
    val sky = LocalSky.current
    val density = LocalDensity.current
    val largeText = density.fontScale >= 1.4f
    val halfDays = HalfDayStatus.entries.mapNotNull { status ->
        summary.pastHalfDays[status]?.let { status to it }
    }
    val completeText = "${summary.completeDays} ngày trọn vẹn"
    val label = buildList {
        add("Nhịp tháng ${summary.month}")
        add("có mặt $present trên $required ngày")
        if (present > 0) add(completeText)
        for ((status, count) in halfDays) add("$count nửa ngày, ${status.label}")
        summary.earlyAverageMinutes?.let { add("sớm trung bình ${DayText.duration(it)}") }
        add(if (summary.averageArrival != null) "giờ đến trung bình $arrival" else "chưa có giờ đến trung bình")
        add(if (summary.averageWorkedMinutes != null) "giờ làm trung bình $worked" else "chưa có giờ làm trung bình")
    }.joinToString(", ")
    FlowRow(
        Modifier.fillMaxWidth().skyCard(26.dp).background(sky.summaryCardTint, RoundedCornerShape(26.dp))
            .clearAndSetSemantics { contentDescription = label }
            .padding(horizontal = 18.dp, vertical = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
        itemVerticalAlignment = Alignment.CenterVertically,
        maxItemsInEachRow = if (largeText) 1 else 2,
    ) {
        ProgressRing(if (required > 0) present.toFloat() / required else 0f, Modifier.size(72.dp)) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                NumericText("$present/$required", style = SkyText.title2.copy(fontSize = 18.sp, lineHeight = 21.sp,
                    fontWeight = FontWeight.Bold, fontFeatureSettings = "tnum"))
                Text("ngày", style = SkyText.caption2.copy(fontWeight = FontWeight.Medium))
            }
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(7.dp)) {
            Column(verticalArrangement = Arrangement.spacedBy(1.dp)) {
                FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text("Nhịp tháng ${summary.month}", style = SkyText.roundedSubheadline.copy(fontSize = 16.sp),
                        fontWeight = FontWeight.Bold)
                    summary.earlyAverageMinutes?.let {
                        NumericText("Sớm TB ${DayText.shortDuration(it)}", SkyText.caption.copy(color = sky.inkSecondary),
                            value = it)
                    }
                }
                if (present > 0) {
                    val style = SkyText.caption.copy(color = sky.inkSecondary, fontWeight = FontWeight.Medium,
                        fontFeatureSettings = "tnum")
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(4.dp),
                        itemVerticalAlignment = Alignment.CenterVertically) {
                        NumericText(completeText, style)
                        for ((status, count) in halfDays) {
                            Row(horizontalArrangement = Arrangement.spacedBy(4.dp),
                                verticalAlignment = Alignment.CenterVertically) {
                                Text("·", style = style)
                                HalfDayIcon(status, sky.inkSecondary, Modifier.size(with(density) { 10.5.sp.toDp() }))
                                Text("$count nửa ngày", style = style)
                            }
                        }
                    }
                }
            }
            FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp),
                maxItemsInEachRow = if (largeText) 1 else 2) {
                SummaryStat(arrival, "Giờ đến TB", Modifier.weight(1f))
                SummaryStat(worked, "Giờ làm TB", Modifier.weight(1f))
            }
        }
    }
}

@Composable
private fun SummaryStat(value: String, label: String, modifier: Modifier) {
    Column(modifier) {
        NumericText(value, style = SkyText.title2.copy(fontFeatureSettings = "tnum", fontWeight = FontWeight.Bold))
        Text(label, color = LocalSky.current.inkSecondary, style = SkyText.caption)
    }
}

private val weekdays = listOf("T2", "T3", "T4", "T5", "T6", "T7", "CN")
private val cellShape = RoundedCornerShape(10.dp)

@Composable
private fun MonthGrid(
    month: HistoryMonth,
    todayKey: DayKey,
    zone: ZoneId,
    photoFile: (String) -> File?,
    companion: Companion,
    onSelect: (DayKey) -> Unit,
) {
    val largeText = LocalDensity.current.fontScale >= 1.4f
    val sky = LocalSky.current
    val shape = RoundedCornerShape(22.dp)
    Column(Modifier.fillMaxWidth().background(sky.softCardSurface, shape).border(1.dp, sky.softCardBorder, shape)
        .padding(start = 12.dp, end = 12.dp, top = 14.dp, bottom = 12.dp),
        verticalArrangement = Arrangement.spacedBy(9.dp)) {
        FlowRow(
            Modifier.fillMaxWidth().padding(horizontal = 2.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalArrangement = Arrangement.spacedBy(5.dp),
            itemVerticalAlignment = Alignment.CenterVertically,
        ) {
            Text(month.title, Modifier.semantics { heading() },
                style = SkyText.title2.copy(fontSize = 20.sp, lineHeight = 25.sp), fontWeight = FontWeight.Bold)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                val (present, required) = month.attendance
                val progress = if (required == 0) 0f else (present.toFloat() / required).coerceIn(0f, 1f)
                Box(Modifier.width(42.dp).height(5.dp).background(sky.track, CircleShape)) {
                    Box(Modifier.fillMaxWidth(progress).height(5.dp).background(sky.accent, CircleShape))
                }
                Text("$present/$required ngày", color = sky.inkSecondary, style = SkyText.caption)
            }
        }
        if (month.showsFullMonthStamp && largeText) FullMonthStamp(month, companion, Modifier.fillMaxWidth())
        BoxWithConstraints(Modifier.fillMaxWidth()) {
            val gridWidth = maxOf(maxWidth, 336.dp)
            val cellGap = ((gridWidth - 336.dp) / 6).coerceIn(0.dp, 6.dp)
            val cellWidth = (gridWidth - cellGap * 6) / 7
            val pixels = with(LocalDensity.current) { (cellWidth.toPx() * 4 / 3).roundToInt() }
            val grid = if (gridWidth > maxWidth) Modifier.horizontalScroll(rememberScrollState()) else Modifier
            Column(grid.width(gridWidth), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(Modifier.fillMaxWidth().clearAndSetSemantics { hideFromAccessibility() },
                    horizontalArrangement = Arrangement.spacedBy(cellGap)) {
                    weekdays.forEach {
                        Text(it, Modifier.weight(1f), color = sky.inkSecondary, textAlign = TextAlign.Center,
                            style = SkyText.caption, fontWeight = FontWeight.SemiBold)
                    }
                }
                Box(Modifier.fillMaxWidth()) {
                    Column(verticalArrangement = Arrangement.spacedBy(cellGap)) {
                        val cells = List<HistoryDay?>(month.leadingBlanks) { null } + month.days
                        cells.chunked(7).forEach { week ->
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(cellGap)) {
                                repeat(7) { column ->
                                    val cell = Modifier.weight(1f).aspectRatio(3f / 4f)
                                    val day = week.getOrNull(column)
                                    if (day == null || day.kind == Kind.Skipped) Spacer(cell)
                                    else DayCell(day, todayKey, zone, photoFile, pixels, onSelect, cell)
                                }
                            }
                        }
                    }
                    if (month.showsFullMonthStamp && !largeText) {
                        val width = cellWidth * month.leadingBlanks + cellGap * (month.leadingBlanks - 1)
                        FullMonthStamp(month, companion, Modifier.width(width).padding(top = 3.dp))
                    }
                }
            }
        }
    }
}

@Composable
private fun FullMonthStamp(month: HistoryMonth, companion: Companion, modifier: Modifier) {
    val sky = LocalSky.current
    Row(modifier.heightIn(min = 44.dp).background(sky.surface, RoundedCornerShape(14.dp))
        .padding(horizontal = 10.dp, vertical = 5.dp),
        horizontalArrangement = Arrangement.spacedBy(9.dp), verticalAlignment = Alignment.CenterVertically) {
        CompanionView(sky, CompanionMood.Joy, kind = companion, size = 32.dp, hasCrown = true, isStatic = true)
        Column(Modifier.weight(1f)) {
            Text("Trọn tháng ${month.month.monthValue}", style = SkyText.roundedFootnote)
            Text("Đủ ${month.attendance.present}/${month.attendance.required} ngày làm",
                color = sky.inkSecondary, style = SkyText.caption2.copy(fontWeight = FontWeight.Medium))
        }
    }
}

@Composable
private fun DayCell(
    day: HistoryDay,
    todayKey: DayKey,
    zone: ZoneId,
    photoFile: (String) -> File?,
    pixels: Int,
    onSelect: (DayKey) -> Unit,
    modifier: Modifier,
) {
    val kind = day.kind
    val entry = (kind as? Kind.Photo)?.checkIn
    val halfDay = day.pastHalfDayStatus(todayKey)
    val hasVideo = entry?.videoFile != null || entry?.checkOut?.videoFile != null
    val dayName = zone.date(day.key)?.let { DayText.long(it, zone) } ?: "Ngày ${day.day}"
    val status = when (kind) {
        is Kind.Photo -> kind.checkIn.photoAccessibilityDetails(day.key, todayKey, zone)
        Kind.Off -> "nghỉ"
        Kind.Missed -> "vắng"
        Kind.NonWork, Kind.Skipped -> "không phải ngày làm"
        Kind.Today -> "hôm nay, chưa có mặt"
        Kind.Future -> "sắp tới"
    }
    val sky = LocalSky.current
    val reduced = LocalReduceMotion.current
    val style = when (kind) {
        Kind.Off -> Modifier.background(sky.surface, cellShape)
        Kind.Missed -> Modifier.border(1.dp, sky.ink.copy(alpha = .20f), cellShape)
        Kind.Today -> Modifier.dashedFrame(sky.accent, 10.dp)
        else -> Modifier
    }
    val click = if (entry != null) Modifier.photoBounds(day.key, cellShape).motionClick { onSelect(day.key) } else Modifier
    Box(modifier.then(style).then(click).clearAndSetSemantics {
        contentDescription = "$dayName, $status" + (if (hasVideo) ", video" else "") + entry?.cameraAccessibilitySuffix(entry.coverKind).orEmpty()
    }) {
        val isStack = entry != null && entry.halfDayStatus == null
        if (entry != null) {
            val outName = entry.checkOut?.photoFile
            val frontName = if (entry.halfDayStatus == HalfDayStatus.missingIn) outName else entry.photoFile
            val front = rememberStoredPhoto(frontName?.let(photoFile), maxDimension = pixels)
            val back = rememberStoredPhoto(outName?.takeIf { isStack }?.let(photoFile), maxDimension = pixels)
            if (back != null) {
                Image(back, null, Modifier.matchParentSize().graphicsLayer {
                    translationX = 2.dp.toPx()
                    translationY = if (reduced) 0f else -2.dp.toPx()
                    rotationZ = if (reduced) 0f else 6f
                    scaleX = if (reduced) 1f else .9f
                    scaleY = scaleX
                }.clip(cellShape), contentScale = ContentScale.Crop)
            }
            Box(Modifier.matchParentSize().padding(if (back != null) 3.dp else 0.dp)
                .clip(cellShape).background(sky.track)) {
                if (front != null) Image(front, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
                Box(Modifier.fillMaxWidth().height(24.dp).background(Brush.verticalGradient(
                    listOf(Color.Black.copy(alpha = .62f), Color.Transparent))))
                val pip = rememberStoredPhoto(entry.secondaryFile(entry.coverKind)?.let(photoFile), maxDimension = pixels / 3)
                if (front != null && pip != null) {
                    CameraPiP(PiPCorner.topTrailing, PiPSurface.Grid) { PiPImage(pip) }
                } else if (entry.isBackCameraOnly) {
                    RearCameraBadge(Modifier.align(Alignment.TopEnd).padding(4.dp), compact = true)
                }
                if (hasVideo) VideoBadge(card = false, Modifier.align(Alignment.BottomEnd).padding(4.dp))
            }
        }
        val ink = if (entry != null) Color.White else sky.inkSecondary
        Text(day.day.toString(), Modifier.padding(if (isStack) 6.dp else 4.dp), color = ink,
            style = SkyText.caption2,
            fontWeight = if (kind == Kind.NonWork || kind == Kind.Future) FontWeight.Normal else FontWeight.Bold)
        if (halfDay != null) {
            HalfDayBadge(halfDay, 16.dp, 9.dp, Modifier.align(Alignment.BottomStart).padding(4.dp))
        }
        if (kind == Kind.Off) {
            Icon(painterResource(R.drawable.ic_moon), null, Modifier.align(Alignment.Center).size(14.dp), tint = ink)
        }
    }
}
