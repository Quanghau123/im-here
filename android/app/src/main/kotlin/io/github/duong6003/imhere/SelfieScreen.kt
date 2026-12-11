package io.github.duong6003.imhere

import android.Manifest
import android.app.admin.DevicePolicyManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.video.FileOutputOptions
import androidx.camera.video.Recording
import androidx.camera.video.VideoRecordEvent
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.ContentTransform
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.currentStateAsState
import io.github.duong6003.imhere.core.DayText
import io.github.duong6003.imhere.core.PhotoKind
import io.github.duong6003.imhere.ui.GlassAction
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.LocalPhotoTransition
import io.github.duong6003.imhere.ui.LocalReduceMotion
import io.github.duong6003.imhere.ui.Motion
import io.github.duong6003.imhere.ui.photoBounds
import io.github.duong6003.imhere.ui.SkyText
import io.github.duong6003.imhere.ui.skyCard
import io.github.duong6003.imhere.ui.skyPill
import java.time.Instant
import java.io.File
import kotlin.math.PI
import kotlin.math.cos
import kotlinx.coroutines.delay

@Composable
internal fun SelfieScreen(
    target: CaptureTarget,
    attendance: AttendanceViewModel,
    active: Boolean,
    originalTime: Instant?,
) {
    val context = LocalContext.current
    val sky = LocalSky.current
    val owner = LocalLifecycleOwner.current
    val reduced = LocalReduceMotion.current
    val haptic = LocalHapticFeedback.current
    val cameraKey = LocalPhotoTransition.current?.cameraKey
    val resumed = owner.lifecycle.currentStateAsState().value.isAtLeast(Lifecycle.State.RESUMED)
    val activeNow by rememberUpdatedState(active)
    val flash = remember { Animatable(0f) }
    var flashTrigger by remember { mutableIntStateOf(0) }
    LaunchedEffect(flashTrigger, reduced) {
        if (flashTrigger > 0) {
            flash.snapTo(if (reduced) .18f else .35f)
            delay(24)
            flash.animateTo(0f, tween(if (reduced) 150 else 180, easing = Motion.easeOut))
        }
    }
    val saving = attendance.saving
    val onClose = attendance::cancelCapture
    val permission = Manifest.permission.CAMERA
    val frontCamera = remember(context) { context.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_FRONT) }
    fun hasPermission() = ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED
    fun cameraDisabled(): Boolean = try {
        context.getSystemService(DevicePolicyManager::class.java)?.getCameraDisabled(null) == true
    } catch (_: SecurityException) {
        false // CameraX also reports when device policy blocks opening the camera.
    }

    var allowed by remember { mutableStateOf(hasPermission()) }
    var restricted by remember { mutableStateOf(cameraDisabled()) }
    var requested by rememberSaveable { mutableStateOf(false) }
    var requesting by remember { mutableStateOf(false) }
    val request = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        allowed = it
        requesting = false
    }
    DisposableEffect(owner) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME) {
                allowed = hasPermission()
                restricted = cameraDisabled()
            }
        }
        owner.lifecycle.addObserver(observer)
        onDispose { owner.lifecycle.removeObserver(observer) }
    }
    var lastPhoto by remember { mutableStateOf<File?>(null) }
    var lastVideo by remember { mutableStateOf<SelfieVideo?>(null) }
    val currentPhoto = attendance.review
    val receivedPhoto = active && currentPhoto != null && lastPhoto != currentPhoto
    val photo = if (active) currentPhoto else lastPhoto
    val video = if (active && photo != null) attendance.reviewVideo else lastVideo
    SideEffect {
        if (currentPhoto != null) {
            lastPhoto = currentPhoto
            lastVideo = attendance.reviewVideo
        }
    }
    LaunchedEffect(active, frontCamera, restricted, photo) {
        if (active && photo == null && frontCamera && !restricted && !hasPermission() && !requested) {
            requested = true
            requesting = true
            request.launch(permission)
        }
    }

    var status by remember { mutableStateOf(CameraStatus.loading) }
    var capture by remember { mutableStateOf<SelfieUseCases?>(null) }
    var recording by remember(target.id) { mutableStateOf<Recording?>(null) }
    var stopping by remember(target.id) { mutableStateOf(false) }
    var discardRecording by remember(target.id) { mutableStateOf(false) }
    var startedAt by remember(target.id) { mutableLongStateOf(0L) }
    var elapsedMs by remember(target.id) { mutableLongStateOf(0L) }
    val elapsedSeconds by remember(target.id) { derivedStateOf { (elapsedMs / 1_000).toInt() } }
    var handsFree by remember(target.id) { mutableStateOf(false) }
    val recordingUi = recording != null && !stopping
    val cameraBusy = recording != null || attendance.takingPhoto
    val takingPhoto = attendance.takingPhoto
    val captureError = attendance.captureError
    var retry by remember { mutableIntStateOf(0) }
    val tag = if (target.kind == PhotoKind.checkIn) "Vào" else "Ra"
    val clock = DayText.clock(originalTime ?: target.time, target.zone)
    val noCamera = !frontCamera || status == CameraStatus.noCamera
    val cameraRestricted = restricted || status == CameraStatus.restricted
    val denied = !allowed && requested && !requesting
    val largeText = LocalDensity.current.fontScale >= 1.4f
    val canCapture = active && resumed && photo == null && allowed && status == CameraStatus.ready && !cameraBusy && !saving
    val captureReady by rememberUpdatedState(canCapture)
    val latestCapture by rememberUpdatedState(capture)

    fun takePhoto() {
        if (!activeNow || !owner.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)) return
        val useCase = latestCapture?.photo ?: return
        if (!hasPermission()) {
            allowed = false
            return
        }
        val shot = attendance.beginPhoto() ?: return
        flashTrigger++
        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
        useCase.takeSelfie(ContextCompat.getMainExecutor(context), shot) { attendance.receivePhoto(shot, it) }
    }

    fun stopRecording() {
        val current = recording ?: return
        if (stopping) return
        stopping = true
        current.stop()
    }

    fun startRecording(free: Boolean): Boolean {
        val useCase = latestCapture?.video ?: return false
        if (!captureReady || recording != null || !hasPermission()) return false
        var temporary: File? = null
        try {
            val raw = File.createTempFile("selfie-raw-", ".mp4", context.cacheDir)
            temporary = raw
            val options = FileOutputOptions.Builder(raw).setDurationLimitMillis(VIDEO_MAX_MS).build()
            discardRecording = false
            startedAt = 0
            elapsedMs = 0
            handsFree = free
            recording = useCase.output.prepareRecording(context, options)
                .start(ContextCompat.getMainExecutor(context)) { event ->
                    when (event) {
                        is VideoRecordEvent.Status -> {
                            startedAt = SystemClock.elapsedRealtime() - event.recordingStats.recordedDurationNanos / 1_000_000
                        }
                        is VideoRecordEvent.Finalize -> {
                            val outcome = recordingOutcome(event.recordingStats.recordedDurationNanos / 1_000_000, event.error, stopping)
                            recording = null
                            stopping = false
                            if (discardRecording || !activeNow || attendance.capture?.id != target.id) {
                                raw.delete()
                            } else when (outcome) {
                                RecordingOutcome.Video -> attendance.receiveVideo(raw)
                                RecordingOutcome.Photo -> {
                                    raw.delete()
                                    takePhoto()
                                }
                                RecordingOutcome.Retry -> {
                                    raw.delete()
                                    Log.w("SelfieScreen", "Recording failed (${event.error})", event.cause)
                                    attendance.reportError("Không quay được video. Thử lại nhé.")
                                }
                            }
                        }
                    }
                }
            haptic.performHapticFeedback(HapticFeedbackType.SegmentTick)
            return true
        } catch (error: Exception) {
            temporary?.delete()
            Log.w("SelfieScreen", "Could not start recording", error)
            attendance.reportError("Không quay được video. Thử lại nhé.")
            return false
        }
    }

    LaunchedEffect(recordingUi) {
        if (recordingUi) {
            while (elapsedMs < VIDEO_MAX_MS) {
                withFrameNanos {
                    if (startedAt != 0L) {
                        elapsedMs = (SystemClock.elapsedRealtime() - startedAt).coerceIn(elapsedMs, VIDEO_MAX_MS)
                    }
                }
            }
        }
    }
    DisposableEffect(owner, target.id) {
        fun cancelRecording() {
            if (recording != null) {
                discardRecording = true
                stopRecording()
            }
        }
        val observer = LifecycleEventObserver { _, event -> if (event == Lifecycle.Event.ON_PAUSE) cancelRecording() }
        owner.lifecycle.addObserver(observer)
        onDispose {
            owner.lifecycle.removeObserver(observer)
            cancelRecording()
        }
    }

    LaunchedEffect(currentPhoto, active) {
        if (receivedPhoto) {
            haptic.performHapticFeedback(HapticFeedbackType.LongPress)
        }
    }

    fun retake() {
        if (saving || !active) return
        haptic.performHapticFeedback(HapticFeedbackType.SegmentTick)
        capture = null
        status = CameraStatus.loading
        retry++
        attendance.discardReview()
    }
    BackHandler(enabled = active) {
        if (recording == null) {
            if (photo != null) retake() else onClose()
        }
    }
    Column(
        Modifier.fillMaxSize().padding(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(Modifier.widthIn(max = 440.dp).fillMaxWidth().heightIn(min = 48.dp)) {
            GlassAction("Đóng camera", onClose, Modifier.align(Alignment.CenterStart).alpha(if (recordingUi) .35f else 1f),
                enabled = active && !saving && recording == null, icon = R.drawable.ic_close, iconOnly = true)
            Row(
                Modifier.align(Alignment.Center).skyPill().padding(horizontal = 14.dp, vertical = 8.dp),
                horizontalArrangement = Arrangement.spacedBy(7.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(Modifier.size(7.dp).graphicsLayer {
                    alpha = if (recordingUi && !reduced) (.675 + .325 * cos(elapsedMs / 1000.0 * 2 * PI)).toFloat() else 1f
                }.background(sky.accent, CircleShape))
                val label = when {
                    recordingUi -> "0:0$elapsedSeconds / 0:05"
                    target.retake -> "Chụp lại · $tag $clock"
                    else -> "$tag · $clock"
                }
                Text(label, style = SkyText.roundedSubheadline.copy(fontFeatureSettings = "tnum"))
            }
        }

        BoxWithConstraints(Modifier.weight(1f).fillMaxWidth().padding(vertical = 15.dp), contentAlignment = Alignment.Center) {
            val frameWidth = minOf(maxWidth, maxHeight * selfieRatio, 420.dp)
            if (frameWidth > 0.dp) {
                val bounds = if (cameraKey == null) Modifier else Modifier.photoBounds(cameraKey, selfieShape)
                Box(
                    Modifier.width(frameWidth).aspectRatio(selfieRatio).then(bounds).shadow(16.dp, selfieShape).clip(selfieShape)
                        .then(if (photo == null && (!allowed || noCamera || cameraRestricted || status == CameraStatus.unavailable)) {
                            Modifier.skyCard(32.dp)
                        } else Modifier.background(sky.viewfinderBottom, selfieShape)),
                    contentAlignment = Alignment.Center,
                ) {
                    AnimatedContent(photo != null, Modifier.fillMaxSize(), transitionSpec = { reviewFade(reduced).using(null) }, label = "Xem lại ảnh") { review ->
                        when {
                            review -> {
                                Box(Modifier.fillMaxSize()) {
                                    val image = rememberStoredPhoto(photo ?: lastPhoto, maxDimension = 1600)
                                    val label = if (video != null) "video" else "ảnh"
                                    if (image != null) Image(image, null, Modifier.fillMaxSize().semantics {
                                        contentDescription = "Xem trước $label ${tag.lowercase()} lúc $clock"
                                        liveRegion = LiveRegionMode.Polite
                                    }, contentScale = ContentScale.Crop)
                                    else CircularProgressIndicator()
                                    if (video != null) {
                                        SelfieVideoPlayback(video.file, active && photo != null)
                                        VideoDurationPill(video.durationMs, Modifier.align(Alignment.TopStart).padding(14.dp))
                                    }
                                    PhotoLabel("$tag $clock", Modifier.align(Alignment.BottomCenter))
                                }
                            }
                            noCamera -> CameraMessage("Thiết bị không có camera", "imin cần camera trước để chụp ảnh chấm công.")
                            cameraRestricted -> CameraMessage("Camera đang bị giới hạn", "Thiết bị đang chặn quyền camera trong cấu hình quản lý.")
                            denied -> CameraMessage(
                                "Cần quyền camera",
                                "Bật quyền camera cho imin trong Cài đặt để chụp ảnh khi có mặt.",
                                privacyNote = true,
                            )
                            !allowed -> CircularProgressIndicator()
                            else -> {
                                key(retry) {
                                    SelfieCamera(focusEnabled = !cameraBusy) { next, useCase ->
                                        status = next
                                        capture = useCase
                                    }
                                }
                                if (status == CameraStatus.unavailable) {
                                    CameraMessage("Camera chưa sẵn sàng", "Kiểm tra quyền truy cập camera rồi thử lại nhé.")
                                } else {
                                    Box(Modifier.fillMaxSize().border(if (recordingUi) 2.5.dp else 1.dp,
                                        if (recordingUi) sky.accent.copy(alpha = .85f) else Color.White.copy(alpha = .25f),
                                        selfieShape))
                                    ViewfinderCorners(Color.White.copy(alpha = if (recordingUi) .15f else .45f), inset = 19.dp, stroke = 2.dp)
                                    if (status == CameraStatus.loading) CircularProgressIndicator()
                                }
                            }
                        }
                    }
                    Box(Modifier.matchParentSize().drawBehind {
                        if (flash.value > 0f) drawRect(Color.White.copy(alpha = flash.value))
                    })
                }
            }
        }

        AnimatedContent(photo != null, Modifier.widthIn(max = 440.dp).fillMaxWidth(),
            transitionSpec = { reviewFade(reduced).using(null) }, label = "Điều khiển camera",
        ) { review ->
            Column(
                Modifier.fillMaxWidth().heightIn(min = if (largeText) 126.dp else 122.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterVertically),
            ) {
                when {
                    review -> ReviewButtons(largeText, saving, active && photo != null, video != null, onRetake = ::retake, onUse = {
                        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                        attendance.usePhoto()
                    })
                    noCamera || cameraRestricted -> GlassAction(
                        if (noCamera) "Đóng" else "Đã hiểu", onClose, Modifier.fillMaxWidth(), primary = true,
                    )
                    denied -> {
                        GlassAction("Mở Cài đặt", {
                            context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null)))
                        }, Modifier.fillMaxWidth(), primary = true)
                        GlassAction("Để sau", onClose, Modifier.fillMaxWidth())
                    }
                    status == CameraStatus.unavailable -> GlassAction("Thử lại", {
                        status = CameraStatus.loading
                        retry++
                    }, primary = true)
                    else -> Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
                        Text(
                            when {
                                captureError -> "Không lưu được ảnh hoặc video. Thử lại nhé."
                                recordingUi && handsFree -> "Chạm nút dừng để kết thúc sớm"
                                recordingUi -> "Thả tay để dừng"
                                capture?.video != null -> "Chạm chụp · Giữ quay 5 giây"
                                else -> "Chạm chụp"
                            },
                            Modifier.semantics { liveRegion = LiveRegionMode.Polite },
                            style = SkyText.caption, fontWeight = FontWeight.Medium, color = sky.inkSecondary,
                            textAlign = TextAlign.Center,
                        )
                        SelfieShutter(
                            canCapture, capture?.video != null, takingPhoto || stopping, recordingUi,
                            elapsedMs = { elapsedMs }, onTap = { takePhoto() },
                            onStart = { startRecording(it) }, onStop = { stopRecording() },
                        )
                    }
                }
            }
        }
    }
}

private fun reviewFade(reduced: Boolean): ContentTransform {
    val timing = if (reduced) tween<Float>(200, easing = Motion.easeInOut) else Motion.spring(250)
    return fadeIn(timing) togetherWith fadeOut(timing)
}

@Composable
private fun CameraMessage(title: String, message: String, privacyNote: Boolean = false) {
    Column(
        Modifier.fillMaxWidth()
            .verticalScroll(rememberScrollState()).padding(18.dp).semantics(mergeDescendants = true) {
                liveRegion = LiveRegionMode.Polite
            },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        val sky = LocalSky.current
        Box(Modifier.size(62.dp).border(3.dp, sky.track, CircleShape), contentAlignment = Alignment.Center) {
            CameraNoticeIcon(sky.inkSecondary)
        }
        Text(title, style = SkyText.title2, textAlign = TextAlign.Center)
        Text(message, style = SkyText.subheadline, color = sky.inkSecondary, textAlign = TextAlign.Center)
        if (privacyNote) Text("Ảnh chỉ lưu trên máy, không tải lên mạng",
            Modifier.skyPill().padding(horizontal = 10.dp, vertical = 6.dp),
            style = SkyText.caption, color = sky.inkSecondary, textAlign = TextAlign.Center)
    }
}

@Composable
private fun CameraNoticeIcon(color: Color) {
    Canvas(Modifier.size(23.dp)) {
        val line = 1.6.dp.toPx()
        val width = size.width
        drawRoundRect(color, Offset(line, width * .24f),
            Size(width - line * 2, width * .64f),
            CornerRadius(4.dp.toPx()),
            style = Stroke(line))
        drawCircle(color, width * .18f, Offset(center.x, width * .56f),
            style = Stroke(line))
        drawLine(color, Offset(width * .37f, width * .13f),
            Offset(width * .63f, width * .13f), line)
    }
}

@Composable
private fun ReviewButtons(
    largeText: Boolean, saving: Boolean, active: Boolean, video: Boolean, onRetake: () -> Unit, onUse: () -> Unit,
) {
    val label = if (saving) "Đang lưu…" else if (video) "Dùng video" else "Dùng ảnh"
    val use: @Composable (Modifier) -> Unit = { modifier ->
        GlassAction(label, onUse, modifier.heightIn(min = 52.dp),
            primary = true, enabled = active && !saving, icon = R.drawable.ic_check, loading = saving)
    }
    val retake: @Composable (Modifier) -> Unit = { modifier ->
        GlassAction("Chụp lại", onRetake, modifier.heightIn(min = 52.dp), enabled = active && !saving, icon = R.drawable.ic_refresh)
    }
    if (largeText) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            use(Modifier.fillMaxWidth())
            retake(Modifier.fillMaxWidth())
        }
    } else {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            retake(Modifier.weight(1f))
            use(Modifier.weight(1.25f))
        }
    }
}
