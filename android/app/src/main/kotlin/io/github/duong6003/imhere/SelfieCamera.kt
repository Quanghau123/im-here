package io.github.duong6003.imhere

import android.graphics.Bitmap
import android.graphics.Matrix
import android.hardware.display.DisplayManager
import android.os.Handler
import android.os.Looper
import android.util.Size
import android.util.Log
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.CameraState
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.MirrorMode
import androidx.camera.core.Preview
import androidx.camera.core.UseCaseGroup
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.video.FallbackStrategy
import androidx.camera.video.Quality
import androidx.camera.video.QualitySelector
import androidx.camera.video.Recorder
import androidx.camera.video.VideoCapture
import androidx.camera.view.PreviewView
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.lifecycle.Observer
import androidx.lifecycle.compose.LocalLifecycleOwner
import io.github.duong6003.imhere.ui.Motion
import java.util.concurrent.Executor
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.asExecutor
import kotlinx.coroutines.delay

internal enum class CameraStatus { loading, ready, noCamera, restricted, unavailable }

internal data class SelfieUseCases(val photo: ImageCapture, val video: VideoCapture<Recorder>?)

@Composable
internal fun SelfieCamera(focusEnabled: Boolean, onStatus: (CameraStatus, SelfieUseCases?) -> Unit) {
    val context = LocalContext.current
    val owner = LocalLifecycleOwner.current
    val report by rememberUpdatedState(onStatus)
    val canFocus by rememberUpdatedState(focusEnabled)
    val view = remember(context) {
        PreviewView(context).apply {
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            scaleType = PreviewView.ScaleType.FILL_CENTER
        }
    }
    var size by remember { mutableStateOf(IntSize.Zero) }
    var camera by remember { mutableStateOf<Camera?>(null) }
    var focus by remember { mutableStateOf<Offset?>(null) }
    var focusTrigger by remember { mutableIntStateOf(0) }
    val focusOpacity = remember { Animatable(0f) }

    Box(Modifier.fillMaxSize()) {
        AndroidView({ view }, Modifier.fillMaxSize().onSizeChanged { size = it })
        Canvas(
            Modifier.fillMaxSize()
                .semantics { contentDescription = "Khung ngắm camera trước" }
                .pointerInput(view, camera, focusEnabled) {
                    if (!focusEnabled) return@pointerInput
                    detectTapGestures { position ->
                        camera?.let {
                            val point = view.meteringPointFactory.createPoint(position.x, position.y)
                            it.cameraControl.startFocusAndMetering(FocusMeteringAction.Builder(point).build())
                            focus = position
                            focusTrigger++
                        }
                    }
                },
        ) {
            focus?.let {
                drawCircle(Color.White.copy(alpha = .85f * focusOpacity.value), 28.dp.toPx(),
                    it, style = Stroke(1.5.dp.toPx()))
            }
        }
    }

    LaunchedEffect(focusTrigger) {
        if (focus != null) {
            focusOpacity.snapTo(1f)
            delay(800)
            focusOpacity.animateTo(0f, tween(150, easing = Motion.easeOut))
            focus = null
        }
    }

    if (size.width > 0 && size.height > 0) {
        DisposableEffect(view, owner, size) {
            val executor = ContextCompat.getMainExecutor(context)
            val future = ProcessCameraProvider.getInstance(context)
            val preview = Preview.Builder().build()
            val capture = ImageCapture.Builder()
                .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
                .setResolutionSelector(ResolutionSelector.Builder().setResolutionStrategy(
                    ResolutionStrategy(Size(1280, 960), ResolutionStrategy.FALLBACK_RULE_CLOSEST_LOWER_THEN_HIGHER),
                ).build())
                .build()
            val recorder = Recorder.Builder().setQualitySelector(
                QualitySelector.from(Quality.FHD, FallbackStrategy.lowerQualityOrHigherThan(Quality.FHD)),
            ).build()
            val video = VideoCapture.Builder(recorder).setMirrorMode(MirrorMode.MIRROR_MODE_ON_FRONT_ONLY).build()
            var useCases = SelfieUseCases(capture, video)
            val displays = context.getSystemService(DisplayManager::class.java)
            val rotationListener = object : DisplayManager.DisplayListener {
                override fun onDisplayAdded(displayId: Int) = Unit
                override fun onDisplayRemoved(displayId: Int) = Unit
                override fun onDisplayChanged(displayId: Int) {
                    view.display?.takeIf { it.displayId == displayId }?.let {
                        capture.targetRotation = it.rotation
                        if (canFocus) video.targetRotation = it.rotation
                    }
                }
            }
            displays.registerDisplayListener(rotationListener, Handler(Looper.getMainLooper()))
            var provider: ProcessCameraProvider? = null
            var boundCamera: Camera? = null
            var disposed = false
            fun updateStatus() {
                val error = boundCamera?.cameraInfo?.cameraState?.value?.error
                when {
                    error?.code == CameraState.ERROR_CAMERA_DISABLED -> report(CameraStatus.restricted, null)
                    error != null -> report(CameraStatus.unavailable, null)
                    view.previewStreamState.value == PreviewView.StreamState.STREAMING -> report(CameraStatus.ready, useCases)
                    else -> report(CameraStatus.loading, null)
                }
            }
            val streamObserver = Observer<PreviewView.StreamState> { updateStatus() }
            val stateObserver = Observer<CameraState> { updateStatus() }

            future.addListener({
                if (disposed) return@addListener
                try {
                    val current = future.get()
                    provider = current
                    val selector = CameraSelector.DEFAULT_FRONT_CAMERA
                    if (!current.hasCamera(selector)) {
                        report(CameraStatus.noCamera, null)
                        return@addListener
                    }
                    val viewport = checkNotNull(view.viewPort)
                    capture.targetRotation = view.display.rotation
                    video.targetRotation = view.display.rotation
                    preview.surfaceProvider = view.surfaceProvider
                    fun group() = UseCaseGroup.Builder().setViewPort(viewport).addUseCase(preview).addUseCase(capture)
                    val bound = try {
                        current.bindToLifecycle(owner, selector, group().addUseCase(video).build())
                    } catch (error: IllegalArgumentException) {
                        Log.w("SelfieCamera", "Front camera does not support simultaneous photo and video", error)
                        useCases = SelfieUseCases(capture, null)
                        current.unbind(preview, capture, video)
                        current.bindToLifecycle(owner, selector, group().build())
                    }
                    boundCamera = bound
                    camera = bound
                    bound.cameraInfo.cameraState.observe(owner, stateObserver)
                    view.previewStreamState.observe(owner, streamObserver)
                } catch (error: Exception) {
                    Log.w("SelfieCamera", "Could not start front camera", error)
                    report(CameraStatus.unavailable, null)
                }
            }, executor)

            onDispose {
                disposed = true
                displays.unregisterDisplayListener(rotationListener)
                view.previewStreamState.removeObserver(streamObserver)
                boundCamera?.cameraInfo?.cameraState?.removeObserver(stateObserver)
                provider?.unbind(preview, capture, video)
                camera = null
            }
        }
    }
}

internal fun ImageCapture.takeSelfie(
    mainExecutor: Executor,
    active: AtomicBoolean,
    onResult: (Result<Bitmap>) -> Unit,
) {
    takePicture(Dispatchers.IO.asExecutor(), object : ImageCapture.OnImageCapturedCallback() {
        override fun onCaptureSuccess(image: ImageProxy) {
            image.use {
                if (!active.get()) return
                val result = runCatching { image.toPortrait() }
                deliver(result)
            }
        }

        override fun onError(exception: ImageCaptureException) = deliver(Result.failure(exception))

        private fun deliver(result: Result<Bitmap>) {
            mainExecutor.execute {
                if (active.get()) onResult(result) else result.getOrNull()?.recycle()
            }
        }
    })
}

private fun ImageProxy.toPortrait(): Bitmap {
    val rotation = imageInfo.rotationDegrees
    val sideways = rotation == 90 || rotation == 270
    val crop = cropRect
    val widthUnit = if (sideways) 10 else 7
    val heightUnit = if (sideways) 7 else 10
    val units = minOf(crop.width() / widthUnit, crop.height() / heightUnit)
    check(units > 0)
    val width = units * widthUnit
    val height = units * heightUnit
    val scale = minOf(1f, 160f / units)
    val transform = Matrix().apply {
        postRotate(rotation.toFloat())
        postScale(-scale, scale)
    }
    val source = toBitmap()
    return try {
        val left = crop.left + (crop.width() - width) / 2
        val top = crop.top + (crop.height() - height) / 2
        Bitmap.createBitmap(source, left, top, width, height, transform, true)
    } finally {
        source.recycle()
    }
}
