package io.github.duong6003.imhere

import android.content.res.Configuration
import android.graphics.Bitmap
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.graphics.scale
import com.kyant.backdrop.backdrops.layerBackdrop
import com.kyant.backdrop.backdrops.rememberLayerBackdrop
import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.DayKey
import io.github.duong6003.imhere.core.DayText
import io.github.duong6003.imhere.core.PhotoKind
import io.github.duong6003.imhere.core.StreakRules
import io.github.duong6003.imhere.core.TodayState
import io.github.duong6003.imhere.core.dayKey
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.LocalSkyBackdrop
import io.github.duong6003.imhere.ui.LocalVisualMotionPaused
import io.github.duong6003.imhere.ui.Sky
import io.github.duong6003.imhere.ui.SkyBackground
import io.github.duong6003.imhere.ui.SkySnapshot
import io.github.duong6003.imhere.ui.SkyText
import io.github.duong6003.imhere.ui.SkyTheme
import io.github.duong6003.imhere.ui.floatingTabSpace
import io.github.duong6003.imhere.ui.rememberSky
import io.github.duong6003.imhere.ui.rememberVisualMotionPaused
import io.github.duong6003.imhere.ui.skyPill
import java.io.FileOutputStream
import java.io.IOException
import java.time.Instant
import java.time.ZoneId
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class MainActivity : ComponentActivity() {
    private val store by lazy { AttendanceStore(filesDir) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val preferences = getSharedPreferences("visual_preferences", MODE_PRIVATE)
        setContent {
            var visual by remember { mutableStateOf(VisualPreferences.load(preferences)) }
            AttendanceApp(
                store = store,
                visual = visual,
                onVisualChange = { next ->
                    next.save(preferences)
                    visual = next
                },
                onSkyChange = { sky ->
                    val transparent = android.graphics.Color.TRANSPARENT
                    val bars = if (sky.isDark) SystemBarStyle.dark(transparent)
                        else SystemBarStyle.light(transparent, transparent)
                    enableEdgeToEdge(statusBarStyle = bars, navigationBarStyle = bars)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) window.isNavigationBarContrastEnforced = false
                },
            )
        }
    }
}

private enum class AppTab(val label: String, val icon: Int) {
    Today("Hôm nay", R.drawable.ic_today),
    History("Lịch sử", R.drawable.ic_history),
    Settings("Cài đặt", R.drawable.ic_settings),
}

@Composable
internal fun minuteClock(): Instant {
    var now by remember { mutableStateOf(Instant.now()) }
    LaunchedEffect(Unit) {
        while (true) {
            now = Instant.now()
            delay(60_000L - Math.floorMod(now.toEpochMilli(), 60_000L))
        }
    }
    return now
}

@Composable
private fun AttendanceApp(
    store: AttendanceStore,
    visual: VisualPreferences,
    onVisualChange: (VisualPreferences) -> Unit,
    onSkyChange: (Sky) -> Unit,
) {
    val scope = rememberCoroutineScope()
    val now = minuteClock()
    val zone = ZoneId.systemDefault()
    val todayKey = zone.dayKey(now)
    val tabState = rememberSaveableStateHolder()
    var tab by rememberSaveable { mutableStateOf(AppTab.Today) }
    var selectedDay by rememberSaveable { mutableStateOf<DayKey?>(null) }
    var selectedPhoto by rememberSaveable { mutableStateOf(PhotoKind.checkIn) }
    var remindersOpen by rememberSaveable { mutableStateOf(false) }
    var data by remember { mutableStateOf<AttendanceData?>(null) }
    var loadFailed by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var earlyCheckout by remember { mutableStateOf<Instant?>(null) }
    var captureKind by rememberSaveable { mutableStateOf<PhotoKind?>(null) }
    var saving by remember { mutableStateOf(false) }
    var mediaRevision by remember { mutableIntStateOf(0) }
    var retentionConfirmation by rememberSaveable { mutableStateOf<Pair<Int, Int>?>(null) }
    val photoFile = remember(store, mediaRevision) { { name: String -> store.photo(name) } }

    fun load() {
        loadFailed = false
        scope.launch {
            withContext(Dispatchers.IO) { runCatching { store.read() } }
                .onSuccess { data = it }
                .onFailure { loadFailed = true }
        }
    }

    LaunchedEffect(store) { load() }

    fun save(message: String, operation: () -> AttendanceData, onSuccess: () -> Unit = {}) {
        if (saving) return
        saving = true
        scope.launch {
            val result = withContext(Dispatchers.IO) { runCatching(operation) }
            saving = false
            result.onSuccess {
                data = it
                onSuccess()
            }.onFailure { error = message }
        }
    }

    fun updateSettings(update: (AttendanceData) -> AttendanceData) {
        save("Không lưu được thay đổi. Thử lại nhé.", { store.updateSettings(update) })
    }

    fun setRetention(days: Int?) {
        updateSettings { it.copy(photoRetentionDays = days) }
    }

    fun chooseRetention(days: Int?) {
        if (days == null) {
            setRetention(null)
            return
        }
        if (saving) return
        saving = true
        scope.launch {
            val result = withContext(Dispatchers.IO) {
                runCatching { store.expiredPhotoDays(days, Instant.now(), zone) }
            }
            saving = false
            result.onSuccess { affected ->
                if (affected > 0) retentionConfirmation = days to affected else setRetention(days)
            }.onFailure { error = "Không kiểm tra được ảnh cũ. Thử lại nhé." }
        }
    }

    fun openDay(day: DayKey, photo: PhotoKind = PhotoKind.checkIn) {
        selectedPhoto = photo
        selectedDay = day
    }

    val snapshot = data
    val kind = captureKind
    val day = selectedDay
    val retention = snapshot?.photoRetentionDays
    LaunchedEffect(retention, todayKey, zone) {
        if (retention != null) {
            val result = withContext(Dispatchers.IO) { runCatching { store.pruneExpiredPhotos(now, zone) } }
            result.onSuccess { if (it) mediaRevision++ }.onFailure {
                mediaRevision++
                error = "Không xoá được một số ảnh cũ."
            }
        }
    }

    BackHandler(enabled = kind == null && (day != null || remindersOpen)) {
        if (day != null) selectedDay = null else remindersOpen = false
    }

    val sky = rememberSky(visual.sky, now.atZone(zone).toLocalTime())
    val streak = remember(snapshot, todayKey, zone) {
        snapshot?.let { StreakRules.streak(it, now, zone) } ?: 0
    }
    val showTabs = snapshot != null && kind == null && day == null
    LaunchedEffect(sky.sky) { onSkyChange(sky.sky) }

    AttendanceScenery(
        sky = sky,
        streak = streak,
        showsCelestialShowcase = (tab == AppTab.Today && day == null) || kind != null,
        visibleTab = tab.takeIf { showTabs },
        onSelectTab = { next ->
            if (next != AppTab.Settings) remindersOpen = false
            tab = next
        },
    ) {
        when {
            snapshot == null -> Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                if (loadFailed) {
                    TextButton(onClick = ::load) { Text("Không đọc được dữ liệu. Thử lại") }
                } else {
                    CircularProgressIndicator()
                }
            }
            kind != null -> SelfieScreen(
                kind = kind,
                zone = zone,
                saving = saving,
                originalTime = day?.let { snapshot.checkins[it] }?.let {
                    if (kind == PhotoKind.checkOut) it.checkOut?.time else it.time
                },
                onClose = { captureKind = null },
                onUsePhoto = { photo ->
                    save("Không lưu được ảnh. Thử chụp lại nhé.", {
                        val writeJpeg: (FileOutputStream, Boolean) -> Unit = { output, compact ->
                            val image = photo.bitmap
                            val stored = if (compact && image.height > 800) image.scale(width = 560, height = 800) else image
                            if (!stored.compress(Bitmap.CompressFormat.JPEG, if (compact) 60 else 80, output)) {
                                throw IOException("JPEG compression failed")
                            }
                        }
                        if (day == null) store.record(kind, photo.time, zone, writeJpeg)
                        else store.retake(kind, day, Instant.now(), zone, writeJpeg)
                    }) {
                        if (day != null) mediaRevision++
                        captureKind = null
                    }
                },
            )
            day != null -> DayDetailScreen(snapshot, day, todayKey, zone, selectedPhoto, photoFile,
                onSelectPhoto = { selectedPhoto = it },
                onClose = { selectedDay = null },
                onRetake = { if (!saving && day == zone.dayKey(Instant.now())) captureKind = it },
            )
            remindersOpen -> ReminderSettingsScreen(snapshot, !saving, ::updateSettings) { remindersOpen = false }
            else -> tabState.SaveableStateProvider(tab.name) {
                when (tab) {
                    AppTab.Today -> Box(Modifier.padding(bottom = floatingTabSpace)) {
                        TodayScreen(
                            data = snapshot,
                            now = now,
                            zone = zone,
                            photoFile = photoFile,
                            companion = visual.companion,
                            onOpenPhoto = ::openDay,
                            onSchedule = { tab = AppTab.Settings },
                            onHold = {
                                val currentTime = Instant.now()
                                val state = TodayState.make(snapshot, currentTime, zone, requiresCheckOutPhoto = true)
                                when {
                                    saving -> Unit
                                    state.canHoldToCheckIn -> captureKind = PhotoKind.checkIn
                                    state.canHoldToCheckOut && state.isNearWorkEnd -> captureKind = PhotoKind.checkOut
                                    state.canHoldToCheckOut -> earlyCheckout = currentTime
                                }
                            },
                            onAction = { action ->
                                save("Không lưu được thay đổi. Thử lại nhé.", { store.apply(action, Instant.now(), zone) })
                            },
                        )
                    }
                    AppTab.History -> HistoryScreen(snapshot, now, zone, photoFile, visual.companion) { openDay(it) }
                    AppTab.Settings -> SettingsScreen(snapshot, !saving, visual, onVisualChange, ::updateSettings, ::chooseRetention) {
                        remindersOpen = true
                    }
                }
            }
        }

        retentionConfirmation?.let { (days, affected) ->
            AlertDialog(
                onDismissRequest = { retentionConfirmation = null },
                title = { Text("Xoá ảnh của $affected ngày cũ hơn $days ngày?") },
                text = { Text("Ảnh đã xoá không lấy lại được. Giờ vào, giờ ra và chuỗi ngày vẫn giữ nguyên.") },
                confirmButton = {
                    TextButton(onClick = {
                        retentionConfirmation = null
                        setRetention(days)
                    }) { Text("Xoá ảnh") }
                },
                dismissButton = { TextButton(onClick = { retentionConfirmation = null }) { Text("Huỷ") } },
            )
        }

        earlyCheckout?.let { time ->
            AlertDialog(
                onDismissRequest = { earlyCheckout = null },
                title = { Text("Ra về lúc ${DayText.clock(time, zone)}?") },
                confirmButton = {
                    TextButton(onClick = {
                        earlyCheckout = null
                        captureKind = PhotoKind.checkOut
                    }) { Text("Ra về") }
                },
                dismissButton = { TextButton(onClick = { earlyCheckout = null }) { Text("Huỷ") } },
            )
        }

        error?.let { message ->
            AlertDialog(
                onDismissRequest = { error = null },
                title = { Text("Không lưu được") },
                text = { Text(message) },
                confirmButton = { TextButton(onClick = { error = null }) { Text("Đóng") } },
            )
        }
    }
}

@Composable
private fun AttendanceScenery(
    sky: SkySnapshot,
    streak: Int,
    showsCelestialShowcase: Boolean,
    visibleTab: AppTab?,
    onSelectTab: (AppTab) -> Unit,
    content: @Composable () -> Unit,
) {
    val paused = rememberVisualMotionPaused()
    val skyBackdrop = rememberLayerBackdrop()
    val tabBackdrop = rememberLayerBackdrop()
    val recordContent = visibleTab == AppTab.History || visibleTab == AppTab.Settings

    SkyTheme(sky.sky) {
        CompositionLocalProvider(LocalSkyBackdrop provides skyBackdrop, LocalVisualMotionPaused provides paused) {
            Box(Modifier.fillMaxSize()) {
                Box(Modifier.matchParentSize().then(if (recordContent) Modifier.layerBackdrop(tabBackdrop) else Modifier)) {
                    SkyBackground(sky, Modifier.matchParentSize().layerBackdrop(skyBackdrop), streak,
                        showsCelestialShowcase = showsCelestialShowcase, paused = paused)
                    val topSpacing = if (LocalConfiguration.current.orientation == Configuration.ORIENTATION_LANDSCAPE) 0.dp else 64.dp
                    val contentInsets = WindowInsets.safeDrawing.union(WindowInsets(top = topSpacing))
                    Box(Modifier.fillMaxSize().windowInsetsPadding(contentInsets)) { content() }
                }
                if (visibleTab != null) {
                    Box(Modifier.matchParentSize().safeDrawingPadding().padding(bottom = 8.dp),
                        contentAlignment = Alignment.BottomCenter) {
                        CompositionLocalProvider(LocalSkyBackdrop provides if (recordContent) tabBackdrop else skyBackdrop) {
                            FloatingTabs(visibleTab, onSelectTab)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun FloatingTabs(selected: AppTab, onSelect: (AppTab) -> Unit) {
    val sky = LocalSky.current
    Row(
        Modifier.shadow(5.dp, CircleShape, clip = false).skyPill().padding(4.dp).selectableGroup(),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AppTab.entries.forEach { tab ->
            val active = selected == tab
            val color = if (active) sky.accentText else sky.ink
            Column(
                Modifier.clip(CircleShape)
                    .background(if (active) sky.track else Color.Transparent)
                    .selectable(active, role = Role.Tab) { onSelect(tab) }
                    .heightIn(min = 52.dp).widthIn(min = 92.dp).padding(horizontal = 9.dp, vertical = 5.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
            ) {
                Icon(painterResource(tab.icon), null, Modifier.size(24.dp), tint = if (active) sky.accent else color)
                Text(tab.label, color = color, style = SkyText.roundedFootnote.copy(fontSize = 10.sp, lineHeight = 13.sp),
                    maxLines = 1)
            }
        }
    }
}
