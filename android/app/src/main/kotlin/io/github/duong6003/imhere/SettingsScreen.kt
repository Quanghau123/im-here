package io.github.duong6003.imhere

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.AnimationVector4D
import androidx.compose.animation.core.TwoWayConverter
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateValueAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TimeInput
import androidx.compose.material3.TimePicker
import androidx.compose.material3.rememberTimePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.DayText
import io.github.duong6003.imhere.core.ReminderPlanner
import io.github.duong6003.imhere.ui.Companion
import io.github.duong6003.imhere.ui.CompanionMood
import io.github.duong6003.imhere.ui.CompanionView
import io.github.duong6003.imhere.ui.GlassAction
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.LocalReduceMotion
import io.github.duong6003.imhere.ui.Motion
import io.github.duong6003.imhere.ui.Sky
import io.github.duong6003.imhere.ui.SkyBackground
import io.github.duong6003.imhere.ui.SkyText
import io.github.duong6003.imhere.ui.LocalFloatingTabSpace
import io.github.duong6003.imhere.ui.skyCard
import io.github.duong6003.imhere.ui.skyPill
import java.time.LocalTime

private val workWeek = (2..7).toList() + 1
private val retentionOptions = listOf(null, 30, 60, 90, 180, 365)
private val repeatIntervals = listOf(5, 10, 15, 30)

@Composable
internal fun SettingsScreen(
    data: AttendanceData,
    enabled: Boolean,
    visual: VisualPreferences,
    onVisualChange: (VisualPreferences) -> Unit,
    onUpdate: ((AttendanceData) -> AttendanceData) -> Unit,
    onRetention: (Int?) -> Unit,
    backup: BackupWorkflow,
    onPickImport: () -> Unit,
    onReminders: () -> Unit,
) {
    val sky = LocalSky.current
    var editingStart by rememberSaveable { mutableStateOf<Boolean?>(null) }
    val start = DayText.clock(data.workStartHour, data.workStartMinute)
    val end = DayText.clock(data.workEndHour, data.workEndMinute)
    val reminders = buildList {
        if (data.remindersOn) add(start)
        if (data.checkoutRemindersOn) add(end)
        if (isNotEmpty() && data.reminderRepeats > 0) {
            add("nhắc lại ${data.reminderRepeats.coerceAtMost(ReminderPlanner.maxRepeats)} lần")
        }
    }.joinToString(" · ").ifEmpty { "Tắt" }

    SettingsColumn {
        val title: @Composable () -> Unit = {
            Text("Cài đặt", Modifier.semantics { heading() }, style = SkyText.largeTitle)
        }
        val status: @Composable () -> Unit = {
            Row(Modifier.skyPill().padding(horizontal = 12.dp, vertical = 6.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                val icon = when (sky) {
                    Sky.Dawn -> R.drawable.ic_sky_dawn
                    Sky.Day -> R.drawable.ic_today
                    Sky.Dusk -> R.drawable.ic_sky_dusk
                    Sky.Night -> R.drawable.ic_sky_night
                }
                Icon(painterResource(icon), null, Modifier.size(14.dp), tint = if (sky.isDark) sky.accentText else sky.accent)
                val mode = if (visual.sky == Sky.Mode.Auto) "Tự động" else "Cố định"
                Text("${sky.title} · $mode", style = SkyText.roundedFootnote)
            }
        }
        if (LocalDensity.current.fontScale >= 1.4f) {
            Column(Modifier.padding(horizontal = 4.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) { title(); status() }
        } else {
            Row(Modifier.fillMaxWidth().padding(horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.weight(1f)) { title() }
                status()
            }
        }
        val skyFooter = if (visual.sky == Sky.Mode.Auto) {
            "Trời đổi màu và ánh sáng theo giờ thật; tự dừng chuyển động khi bật Giảm chuyển động hoặc Nguồn điện thấp."
        } else {
            "Giữ cố định màu ${sky.title.lowercase()} cả ngày."
        }
        SettingsSection("Bầu trời", skyFooter) {
            SkyPicker(visual.sky, enabled) { onVisualChange(visual.copy(sky = it)) }
        }
        SettingsSection("Linh vật", "Linh vật chỉ hiện ở vòng chờ vào làm, mép ảnh hôm nay và tem trọn tháng, không bao giờ che ảnh.") {
            CompanionPicker(visual.companion, enabled) { onVisualChange(visual.copy(companion = it)) }
        }
        SettingsSection("Ngày làm việc", "Ngày nghỉ hay tăng ca bất chợt thì đánh dấu ngay ở màn Hôm nay.") {
            WeekdayPicker(data.workDays, enabled) { day ->
                onUpdate { it.copy(workDays = if (day in it.workDays) it.workDays - day else it.workDays + day) }
            }
        }
        SettingsSection("Giờ làm", "Giờ vào và giờ tan dùng cho nhịp ngày hôm nay và lịch nhắc nhở.") {
            ValueRow("Vào làm lúc", start, enabled) { editingStart = true }
            SettingsDivider()
            ValueRow("Giờ tan làm", end, enabled) { editingStart = false }
            SettingsDivider()
            ValueRow("Nhắc nhở", reminders, enabled, icon = R.drawable.ic_chevron_right, onClick = onReminders)
        }
        SettingsSection("Ảnh", "Xoá ảnh cũ chỉ xoá ảnh, giờ vào, giờ ra và chuỗi ngày vẫn giữ. Ảnh nhẹ lưu nhỏ hơn (800px) để tiết kiệm dung lượng, áp dụng cho ảnh chụp từ giờ.") {
            ChoiceRow("Tự xoá ảnh cũ", data.photoRetentionDays, retentionOptions, ::retentionTitle, enabled, onRetention)
            SettingsDivider()
            SwitchRow("Lưu ảnh nhẹ", data.compactPhotos, enabled) { value ->
                onUpdate { it.copy(compactPhotos = value) }
            }
        }
        BackupSettingsSection(backup, enabled, onPickImport)
    }
    editingStart?.let { startTime ->
        WorkTimeDialog(
            title = if (startTime) "Vào làm lúc" else "Giờ tan làm",
            hour = if (startTime) data.workStartHour else data.workEndHour,
            minute = if (startTime) data.workStartMinute else data.workEndMinute,
            onDismiss = { editingStart = null },
            onSave = { hour, minute ->
                editingStart = null
                onUpdate {
                    if (startTime) it.copy(workStartHour = hour, workStartMinute = minute)
                    else it.copy(workEndHour = hour, workEndMinute = minute)
                }
            },
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun WorkTimeDialog(
    title: String,
    hour: Int,
    minute: Int,
    onDismiss: () -> Unit,
    onSave: (Int, Int) -> Unit,
) {
    val state = rememberTimePickerState(hour.coerceIn(0, 23), minute.coerceIn(0, 59), is24Hour = true)
    val window = LocalWindowInfo.current.containerSize
    val compact = with(LocalDensity.current) {
        window.height.toDp() < 500.dp || window.width.toDp() < 360.dp || fontScale >= 1.4f
    }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = {
            Box(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()), contentAlignment = Alignment.Center) {
                if (compact) TimeInput(state) else TimePicker(state)
            }
        },
        confirmButton = { TextButton(onClick = { onSave(state.hour, state.minute) }) { Text("Lưu") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Huỷ") } },
    )
}

@Composable
private fun WeekdayPicker(selected: Set<Int>, enabled: Boolean, onToggle: (Int) -> Unit) {
    val sky = LocalSky.current
    val haptic = LocalHapticFeedback.current
    val reduced = LocalReduceMotion.current
    BoxWithConstraints(Modifier.fillMaxWidth().padding(vertical = 12.dp).selectableGroup()) {
        val available = maxWidth
        val columns = (available / 48.dp).toInt()
        val daysPerRow = if (columns >= 7) 7 else minOf(4, columns.coerceAtLeast(1))
        Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
            for (week in workWeek.chunked(daysPerRow)) {
                val gap = ((available - 48.dp * week.size) / (week.size - 1).coerceAtLeast(1)).coerceIn(0.dp, 4.dp)
                Row(horizontalArrangement = Arrangement.spacedBy(gap)) {
                    for (day in week) {
                        val picked = day in selected
                        val timing = if (reduced) tween<Color>(200, easing = Motion.easeInOut) else Motion.spring(200, .15f)
                        val fill = animateColorAsState(if (picked) sky.ink else sky.track, timing, label = "Nền ngày làm")
                        val ink = animateColorAsState(if (picked) sky.inkInverse else sky.inkSecondary, timing, label = "Chữ ngày làm")
                        Box(Modifier.size(48.dp).selectable(picked,
                            enabled = enabled && (!picked || selected.size > 1), role = Role.Checkbox) {
                                haptic.performHapticFeedback(HapticFeedbackType.SegmentTick)
                                onToggle(day)
                            }.semantics { contentDescription = DayText.weekdayName(day) },
                            contentAlignment = Alignment.Center) {
                            Box(Modifier.size(40.dp).clip(CircleShape).drawBehind { drawRect(fill.value) },
                                contentAlignment = Alignment.Center) {
                                val fontScale = LocalDensity.current.fontScale
                                Text(if (day == 1) "CN" else "T$day",
                                    Modifier.semantics { hideFromAccessibility() },
                                    color = ink.value,
                                    style = SkyText.roundedFootnote.copy(
                                        fontSize = (13 * minOf(fontScale, 1.5f) / fontScale).sp,
                                        lineHeight = (18 * minOf(fontScale, 1.5f) / fontScale).sp,
                                    ), textAlign = TextAlign.Center, maxLines = 1)
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun SkyPicker(selected: Sky.Mode, enabled: Boolean, onSelect: (Sky.Mode) -> Unit) {
    val sky = LocalSky.current
    val haptic = LocalHapticFeedback.current
    val large = LocalDensity.current.fontScale >= 1.35f
    PickerOutline(selected) { outline ->
        Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 18.dp).selectableGroup(),
            verticalArrangement = Arrangement.spacedBy(12.dp)) {
            val columns = if (large) 3 else 5
            Sky.Mode.entries.chunked(columns).forEach { row ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    row.forEach { mode ->
                        val picked = selected == mode
                        Column(
                            Modifier.weight(1f).selectable(picked, enabled = enabled, role = Role.RadioButton) {
                                if (!picked) {
                                    haptic.performHapticFeedback(HapticFeedbackType.SegmentTick)
                                    onSelect(mode)
                                }
                            },
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(4.dp),
                        ) {
                            Box(Modifier.fillMaxWidth().aspectRatio(.75f)
                                .then(outline(mode))
                                .padding(4.dp).clip(RoundedCornerShape(10.dp)), contentAlignment = Alignment.Center) {
                                if (mode == Sky.Mode.Auto) {
                                    Row(Modifier.matchParentSize()) {
                                        Sky.entries.forEach { phase ->
                                            SkyBackground(Sky.resolve(Sky.Mode.entries.first { it.fixed == phase }, LocalTime.MIDNIGHT),
                                                Modifier.weight(1f), paused = true)
                                        }
                                    }
                                    Icon(painterResource(R.drawable.ic_clock), null,
                                        Modifier.background(Sky.autoBadgeFill, CircleShape).padding(4.dp).size(16.dp),
                                        tint = Sky.autoBadgeInk)
                                } else {
                                    SkyBackground(Sky.resolve(mode, LocalTime.MIDNIGHT), Modifier.matchParentSize(),
                                        showsCelestialShowcase = true, paused = true)
                                }
                            }
                            Text(mode.title, color = if (picked) sky.ink else sky.inkSecondary, textAlign = TextAlign.Center,
                                style = SkyText.caption2, fontWeight = if (picked) FontWeight.Bold else FontWeight.Medium)
                        }
                    }
                    repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
                }
            }
        }
    }
}

@Composable
private fun CompanionPicker(selected: Companion, enabled: Boolean, onSelect: (Companion) -> Unit) {
    val sky = LocalSky.current
    val haptic = LocalHapticFeedback.current
    PickerOutline(selected) { outline ->
        Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 18.dp).selectableGroup(),
            verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Companion.entries.chunked(3).forEach { row ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    row.forEach { kind ->
                        val picked = selected == kind
                        Column(
                            Modifier.weight(1f).selectable(picked, enabled = enabled, role = Role.RadioButton) {
                                if (!picked) {
                                    haptic.performHapticFeedback(HapticFeedbackType.SegmentTick)
                                    onSelect(kind)
                                }
                            },
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(3.dp),
                        ) {
                            Box(Modifier.fillMaxWidth().height(70.dp)
                                .then(outline(kind))
                                .padding(4.dp).background(sky.ink.copy(alpha = .055f), RoundedCornerShape(10.dp)),
                                contentAlignment = Alignment.Center) {
                                if (kind == Companion.Off) Icon(painterResource(R.drawable.ic_blocked), null, Modifier.size(28.dp),
                                    tint = sky.inkSecondary)
                                else CompanionView(sky, CompanionMood.Happy, kind = kind, size = 44.dp, isStatic = true)
                            }
                            Text(kind.title, color = if (picked) sky.ink else sky.inkSecondary, textAlign = TextAlign.Center,
                                style = SkyText.caption, fontWeight = if (picked) FontWeight.Bold else FontWeight.Medium)
                        }
                    }
                }
            }
        }
    }
}

private val rectConverter = TwoWayConverter<Rect, AnimationVector4D>(
    { AnimationVector4D(it.left, it.top, it.right, it.bottom) },
    { Rect(it.v1, it.v2, it.v3, it.v4) },
)

@Composable
private fun <T> PickerOutline(selected: T, content: @Composable (@Composable (T) -> Modifier) -> Unit) {
    val reduced = LocalReduceMotion.current
    val sky = LocalSky.current
    val positions = remember { mutableStateMapOf<T, Rect>() }
    var origin by remember { mutableStateOf(Offset.Zero) }
    Box(Modifier.onGloballyPositioned { origin = it.positionInRoot() }) {
        content { item ->
            if (reduced) {
                val color = animateColorAsState(if (item == selected) sky.accent else Color.Transparent,
                    tween(200, easing = Motion.easeInOut), label = "Viền đã chọn")
                Modifier.drawBehind {
                    val inset = 1.25.dp.toPx()
                    drawRoundRect(color.value, Offset(inset, inset),
                        Size(size.width - inset * 2, size.height - inset * 2),
                        CornerRadius(14.dp.toPx() - inset), style = Stroke(inset * 2))
                }
            } else Modifier.onGloballyPositioned {
                positions[item] = Rect(it.positionInRoot(), Size(it.size.width.toFloat(), it.size.height.toFloat()))
            }
        }
        val bounds = positions[selected]
        if (!reduced && bounds != null) {
            val rect = animateValueAsState(bounds.translate(-origin), rectConverter,
                Motion.spring(200, .15f), label = "Trượt viền chọn")
            Box(Modifier.matchParentSize().drawBehind {
                val inset = 1.25.dp.toPx()
                val frame = rect.value
                drawRoundRect(sky.accent, frame.topLeft + Offset(inset, inset),
                    Size(frame.width - inset * 2, frame.height - inset * 2),
                    CornerRadius(14.dp.toPx() - inset), style = Stroke(inset * 2))
            })
        }
    }
}

@Composable
internal fun ReminderSettingsScreen(
    data: AttendanceData,
    enabled: Boolean,
    onUpdate: ((AttendanceData) -> AttendanceData) -> Unit,
    onBack: () -> Unit,
) {
    val permission = rememberReminderPermissions { value -> onUpdate { it.copy(alarmRemindersOn = value) } }
    SettingsColumn {
        Box(Modifier.fillMaxWidth().heightIn(min = 44.dp), contentAlignment = Alignment.Center) {
            GlassAction("Quay lại", onBack, Modifier.align(Alignment.CenterStart),
                icon = R.drawable.ic_chevron_left, iconOnly = true)
            Text("Nhắc nhở", Modifier.semantics { heading() }, style = SkyText.headline)
        }
        if (data.remindersOn || data.checkoutRemindersOn) ReminderPermissionBanner(permission.access)
        SettingsSection("Đúng giờ") {
            val start = DayText.clock(data.workStartHour, data.workStartMinute)
            val end = DayText.clock(data.workEndHour, data.workEndMinute)
            SwitchRow("Vào làm lúc $start", data.remindersOn, enabled) { value ->
                onUpdate { it.copy(remindersOn = value) }
                if (value) permission.requestNotifications()
            }
            SettingsDivider()
            SwitchRow("Tan làm lúc $end", data.checkoutRemindersOn, enabled) { value ->
                onUpdate { it.copy(checkoutRemindersOn = value) }
                if (value) permission.requestNotifications()
            }
        }
        SettingsSection("Khi trễ", "Chỉ báo đúng giờ khi bạn chưa chụp mốc đó. Nhắc lại dừng ngay khi bạn đã chụp.") {
            val count = data.reminderRepeats.coerceIn(0, ReminderPlanner.maxRepeats)
            SwitchRow("Nhắc lại", count > 0, enabled) { value ->
                onUpdate { it.copy(reminderRepeats = if (value) 1 else 0) }
            }
            if (count > 0) {
                SettingsDivider()
                ChoiceRow("Cách nhau", data.reminderRepeatMinutes, repeatIntervals, { "$it phút" }, enabled) { minutes ->
                    onUpdate { it.copy(reminderRepeatMinutes = minutes) }
                }
                SettingsDivider()
                Row(
                    Modifier.fillMaxWidth().heightIn(min = 52.dp).padding(horizontal = 20.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text("Thêm $count lần", Modifier.weight(1f), style = SkyText.body)
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        StepButton(increment = false, "Giảm số lần nhắc lại", enabled && count > 1) {
                            onUpdate { it.copy(reminderRepeats = count - 1) }
                        }
                        StepButton(increment = true, "Tăng số lần nhắc lại", enabled && count < ReminderPlanner.maxRepeats) {
                            onUpdate { it.copy(reminderRepeats = count + 1) }
                        }
                    }
                }
                SettingsDivider()
                SwitchRow("Reo như báo thức", data.alarmRemindersOn, enabled) { value ->
                    permission.setAlarm(value)
                }
                if (data.alarmRemindersOn && !permission.access.fullScreen) FullScreenPermissionLink()
            }
        }
    }
}

@Composable
private fun StepButton(increment: Boolean, label: String, enabled: Boolean, onClick: () -> Unit) {
    val sky = LocalSky.current
    Box(Modifier.size(48.dp).clickable(enabled = enabled, role = Role.Button, onClick = onClick)
        .semantics { contentDescription = label }, contentAlignment = Alignment.Center) {
        val shape = if (increment) RoundedCornerShape(topEnd = 20.dp, bottomEnd = 20.dp)
            else RoundedCornerShape(topStart = 20.dp, bottomStart = 20.dp)
        Box(Modifier.fillMaxWidth().height(31.dp).background(sky.track, shape), contentAlignment = Alignment.Center) {
            val icon = if (increment) R.drawable.ic_add else R.drawable.ic_remove
            Icon(painterResource(icon), null, Modifier.size(20.dp),
                tint = if (enabled) sky.ink else sky.ink.copy(alpha = .35f))
        }
    }
}

@Composable
private fun SettingsColumn(content: @Composable ColumnScope.() -> Unit) {
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState())
            .padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = LocalFloatingTabSpace.current + 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Column(Modifier.widthIn(max = 520.dp).fillMaxWidth(),
            verticalArrangement = Arrangement.spacedBy(15.dp), content = content)
    }
}

@Composable
internal fun SettingsSection(title: String, footer: String? = null, content: @Composable ColumnScope.() -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(9.dp)) {
        Text(title, Modifier.padding(horizontal = 20.dp).semantics { heading() }, style = SkyText.headline)
        Column(Modifier.fillMaxWidth().skyCard(), content = content)
        if (footer != null) Text(footer, Modifier.padding(horizontal = 20.dp),
            color = LocalSky.current.inkSecondary, style = SkyText.footnote)
    }
}

@Composable
internal fun SettingsDivider() {
    HorizontalDivider(Modifier.padding(horizontal = 20.dp), color = LocalSky.current.track)
}

@Composable
private fun ValueRow(title: String, value: String, enabled: Boolean, icon: Int? = null, onClick: () -> Unit) {
    Row(Modifier.fillMaxWidth().heightIn(min = 52.dp).clickable(enabled = enabled, role = Role.Button, onClick = onClick)
        .padding(horizontal = 20.dp, vertical = 8.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(title, Modifier.weight(1f), style = SkyText.body)
        Text(value, Modifier.widthIn(max = 160.dp), color = LocalSky.current.accentText,
            style = SkyText.subheadline, textAlign = TextAlign.End)
        if (icon != null) Icon(painterResource(icon), null, Modifier.size(18.dp), tint = LocalSky.current.inkSecondary)
    }
}

@Composable
private fun SwitchRow(title: String, checked: Boolean, enabled: Boolean, onChange: (Boolean) -> Unit) {
    val sky = LocalSky.current
    val reduced = LocalReduceMotion.current
    val thumb = animateDpAsState(if (checked) 22.dp else 0.dp,
        if (reduced) snap() else Motion.spring(200, .15f), label = "Công tắc")
    val track = animateColorAsState(if (checked) sky.accent else sky.tick,
        tween(200, easing = Motion.easeInOut), label = "Màu công tắc")
    Row(
        Modifier.fillMaxWidth().heightIn(min = 52.dp)
            .toggleable(checked, enabled = enabled, role = Role.Switch, onValueChange = onChange)
            .padding(horizontal = 20.dp, vertical = 6.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(title, Modifier.weight(1f), style = SkyText.body)
        Box(Modifier.size(62.dp, 28.dp).clip(CircleShape).drawBehind { drawRect(track.value) }.padding(2.dp),
            contentAlignment = Alignment.CenterStart) {
            Spacer(Modifier.offset { IntOffset(thumb.value.roundToPx(), 0) }.width(36.dp).height(24.dp)
                .background(Color.White, CircleShape))
        }
    }
}

@Composable
private fun <T> ChoiceRow(
    title: String,
    value: T,
    options: List<T>,
    label: (T) -> String,
    enabled: Boolean,
    onChoose: (T) -> Unit,
) {
    var open by rememberSaveable { mutableStateOf(false) }
    ValueRow(title, label(value), enabled) { open = true }
    if (open) {
        AlertDialog(
            onDismissRequest = { open = false },
            title = { Text(title) },
            text = {
                Column(Modifier.verticalScroll(rememberScrollState()).selectableGroup()) {
                    options.forEach { option ->
                        Row(
                            Modifier.fillMaxWidth().heightIn(min = 48.dp)
                                .selectable(value == option, role = Role.RadioButton) {
                                    open = false
                                    if (value != option) onChoose(option)
                                },
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            RadioButton(value == option, onClick = null)
                            Text(label(option))
                        }
                    }
                }
            },
            confirmButton = { TextButton(onClick = { open = false }) { Text("Đóng") } },
        )
    }
}

private fun retentionTitle(days: Int?): String = when (days) {
    null -> "Không bao giờ"
    365 -> "Sau 1 năm"
    else -> "Sau $days ngày"
}
