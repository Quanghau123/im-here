package io.github.duong6003.imhere

import android.Manifest
import android.app.admin.DevicePolicyManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.ImageCapture
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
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
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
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
import io.github.duong6003.imhere.core.DayText
import io.github.duong6003.imhere.core.PhotoKind
import io.github.duong6003.imhere.ui.GlassAction
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.SkyText
import io.github.duong6003.imhere.ui.skyCard
import io.github.duong6003.imhere.ui.skyPill
import java.time.Instant
import java.time.ZoneId
import kotlinx.coroutines.launch

@Composable
internal fun SelfieScreen(
    kind: PhotoKind,
    zone: ZoneId,
    saving: Boolean,
    originalTime: Instant?,
    onClose: () -> Unit,
    onUsePhoto: (Selfie) -> Unit,
) {
    val context = LocalContext.current
    val sky = LocalSky.current
    val owner = LocalLifecycleOwner.current
    val scope = rememberCoroutineScope()
    val now = minuteClock()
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
    LaunchedEffect(frontCamera, restricted) {
        if (frontCamera && !restricted && !hasPermission() && !requested) {
            requested = true
            requesting = true
            request.launch(permission)
        }
    }

    var status by remember { mutableStateOf(CameraStatus.loading) }
    var capture by remember { mutableStateOf<ImageCapture?>(null) }
    var takingPhoto by remember { mutableStateOf(false) }
    var captureError by remember { mutableStateOf(false) }
    var retry by remember { mutableIntStateOf(0) }
    var review by remember { mutableStateOf<Selfie?>(null) }
    val photo = review
    val tag = if (kind == PhotoKind.checkIn) "Vào" else "Ra"
    val clock = DayText.clock(originalTime ?: photo?.time ?: now, zone)
    val noCamera = !frontCamera || status == CameraStatus.noCamera
    val cameraRestricted = restricted || status == CameraStatus.restricted
    val denied = !allowed && requested && !requesting
    val largeText = LocalDensity.current.fontScale >= 1.4f

    BackHandler { if (!saving) onClose() }
    Column(
        Modifier.fillMaxSize().padding(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(Modifier.widthIn(max = 440.dp).fillMaxWidth().heightIn(min = 48.dp)) {
            GlassAction("×", onClose, Modifier.align(Alignment.CenterStart)
                .semantics { contentDescription = "Đóng camera" }, enabled = !saving)
            Row(
                Modifier.align(Alignment.Center).skyPill().padding(horizontal = 14.dp, vertical = 8.dp),
                horizontalArrangement = Arrangement.spacedBy(7.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(Modifier.size(7.dp).background(sky.accent, CircleShape))
                Text("$tag · $clock", style = SkyText.roundedSubheadline)
            }
        }

        BoxWithConstraints(Modifier.weight(1f).fillMaxWidth().padding(vertical = 15.dp), contentAlignment = Alignment.Center) {
            val frameWidth = minOf(maxWidth, maxHeight * selfieRatio, 420.dp)
            if (frameWidth > 0.dp) {
                Box(
                    Modifier.width(frameWidth).aspectRatio(selfieRatio).shadow(16.dp, selfieShape).clip(selfieShape)
                        .then(if (photo == null && (!allowed || noCamera || cameraRestricted || status == CameraStatus.unavailable)) {
                            Modifier.skyCard(32.dp)
                        } else Modifier.background(sky.viewfinderBottom, selfieShape)),
                    contentAlignment = Alignment.Center,
                ) {
                    when {
                        photo != null -> {
                            Box(Modifier.fillMaxSize().clearAndSetSemantics {
                                contentDescription = "Xem trước ảnh ${tag.lowercase()} lúc $clock"
                                liveRegion = LiveRegionMode.Polite
                            }) {
                                Image(photo.bitmap.asImageBitmap(), null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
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
                                SelfieCamera { next, useCase ->
                                    status = next
                                    capture = useCase
                                }
                            }
                            if (status == CameraStatus.unavailable) {
                                CameraMessage("Camera chưa sẵn sàng", "Kiểm tra quyền truy cập camera rồi thử lại nhé.")
                            } else {
                                Box(Modifier.fillMaxSize().border(1.dp, Color.White.copy(alpha = .25f), selfieShape))
                                ViewfinderCorners(Color.White.copy(alpha = .45f), inset = 19.dp, stroke = 2.dp)
                                if (status == CameraStatus.loading) CircularProgressIndicator()
                            }
                        }
                    }
                }
            }
        }

        Column(
            Modifier.widthIn(max = 440.dp).fillMaxWidth().heightIn(min = if (largeText) 126.dp else 122.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterVertically),
        ) {
            when {
                photo != null -> ReviewButtons(largeText, saving, onRetake = {
                    capture = null
                    status = CameraStatus.loading
                    review = null
                }, onUse = { onUsePhoto(photo) })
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
                else -> {
                    Text(
                        if (captureError) "Không chụp được ảnh. Thử lại nhé." else "Chạm chụp",
                        Modifier.semantics { liveRegion = LiveRegionMode.Polite },
                        style = SkyText.caption, fontWeight = FontWeight.Medium, color = sky.inkSecondary,
                        textAlign = TextAlign.Center,
                    )
                    Box(
                        Modifier.size(76.dp).clip(CircleShape)
                            .background(Color.White.copy(alpha = .46f))
                            .border(3.dp, sky.ink.copy(alpha = .3f), CircleShape)
                            .clickable(
                                enabled = allowed && status == CameraStatus.ready && !takingPhoto,
                                role = Role.Button,
                                onClickLabel = "Chụp ảnh",
                            ) {
                                val useCase = capture
                                if (useCase != null && !takingPhoto) {
                                    takingPhoto = true
                                    captureError = false
                                    useCase.takeSelfie { result ->
                                        scope.launch {
                                            takingPhoto = false
                                            result.onSuccess { review = it }.onFailure { captureError = true }
                                        }
                                    }
                                }
                            }
                            .semantics { contentDescription = "Chụp ảnh" },
                        contentAlignment = Alignment.Center,
                    ) {
                        if (takingPhoto) CircularProgressIndicator(Modifier.size(36.dp))
                        else Box(Modifier.size(62.dp).background(Color.White, CircleShape))
                    }
                }
            }
        }
    }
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
private fun ReviewButtons(largeText: Boolean, saving: Boolean, onRetake: () -> Unit, onUse: () -> Unit) {
    val use: @Composable (Modifier) -> Unit = { modifier ->
        GlassAction(if (saving) "Đang lưu…" else "✓  Dùng ảnh", onUse, modifier.heightIn(min = 52.dp),
            primary = true, enabled = !saving)
    }
    val retake: @Composable (Modifier) -> Unit = { modifier ->
        GlassAction("↻  Chụp lại", onRetake, modifier.heightIn(min = 52.dp), enabled = !saving)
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
