package io.github.duong6003.imhere

import android.app.Application
import android.graphics.Bitmap
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.graphics.scale
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.viewModelScope
import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.DayKey
import io.github.duong6003.imhere.core.PhotoKind
import java.io.File
import java.io.IOException
import java.time.Instant
import java.time.ZoneId
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

internal data class CaptureFeedback(val day: DayKey, val kind: PhotoKind, val previousData: AttendanceData? = null) {
    val saved get() = previousData != null
}

internal class AttendanceViewModel(
    application: Application,
    private val savedState: SavedStateHandle,
) : AndroidViewModel(application) {
    val store = (application as ImHereApplication).attendanceStore
    private val drafts = File(application.filesDir, "capture-drafts")

    var data by mutableStateOf<AttendanceData?>(null)
        private set
    var canWrite by mutableStateOf(false)
        private set
    var recoveryMessage by mutableStateOf<String?>(null)
        private set
    var error by mutableStateOf<String?>(null)
        private set
    var saving by mutableStateOf(false)
        private set
    val thumbnailNamespace = Any()
    var captureFeedback by mutableStateOf<CaptureFeedback?>(null)
        private set
    var mediaRevision by mutableIntStateOf(0)
        private set

    var capture by mutableStateOf(CaptureTarget.restore(savedState["capture"]))
        private set
    var earlyCheckout by mutableStateOf(CaptureTarget.restore(savedState["earlyCheckout"]))
        private set
    var review by mutableStateOf<File?>(null)
        private set
    var takingPhoto by mutableStateOf(false)
        private set
    var captureError by mutableStateOf(false)
        private set
    private var pendingShot: AtomicBoolean? = null

    init {
        load()
    }

    fun load() {
        if (saving) return
        saving = true
        val target = capture
        viewModelScope.launch {
            val result = withContext(Dispatchers.IO) {
                runCatching {
                    val opened = store.open()
                    // Keep recent drafts for other restorable activities and the active draft regardless of age.
                    val stale = System.currentTimeMillis() - 86_400_000L
                    drafts.listFiles()?.filter { it.nameWithoutExtension != target?.id && it.lastModified() < stale }
                        ?.forEach { it.delete() }
                    val photo = target?.let(::draft)
                    val done = target != null && target.isCommitted(opened.data, draft(target), receipt(target))
                    Triple(opened, photo?.takeIf { it.isFile }, done)
                }
            }
            saving = false
            result.onSuccess { (opened, photo, done) ->
                data = opened.data
                canWrite = true
                recoveryMessage = opened.recoveryFolder?.let {
                    "Dữ liệu chấm công bị hỏng. Bản gốc và ảnh cũ được giữ trong $it. Ứng dụng đã mở kho mới."
                }
                when {
                    done || opened.recoveryFolder != null -> closeCapture()
                    target != null -> {
                        review = photo
                        checkCaptureDay(target)
                    }
                }
            }.onFailure {
                data = AttendanceData()
                canWrite = false
                recoveryMessage = "Không mở được kho chấm công. Dữ liệu gốc vẫn được giữ. Thử mở lại để tiếp tục chấm công."
            }
        }
    }

    fun openCapture(target: CaptureTarget) {
        if (!canWrite || saving || !checkCaptureDay(target)) return
        updateCapture(target)
    }

    fun confirmEarlyCheckout(target: CaptureTarget?) {
        earlyCheckout = target
        savedState["earlyCheckout"] = target?.save()
    }

    fun cancelEarlyCheckout() {
        earlyCheckout?.let { captureFeedback = CaptureFeedback(it.day, it.kind) }
        confirmEarlyCheckout(null)
    }

    private fun checkCaptureDay(target: CaptureTarget): Boolean {
        try {
            target.checkDay(Instant.now())
            return true
        } catch (_: CaptureDayChanged) {
            if (capture == target) closeCapture()
            error = "Đã sang ngày mới. Hãy mở lại Hôm nay để chấm công cho ngày hiện tại."
            return false
        }
    }

    fun beginPhoto(): AtomicBoolean? {
        val target = capture ?: return null
        if (takingPhoto || saving || !checkCaptureDay(target)) return null
        takingPhoto = true
        captureError = false
        return AtomicBoolean(true).also { pendingShot = it }
    }

    fun receivePhoto(shot: AtomicBoolean, result: Result<Bitmap>) {
        val target = capture
        val bitmap = result.getOrNull()
        if (target == null || pendingShot !== shot) {
            bitmap?.recycle()
            return
        }
        if (bitmap == null) {
            pendingShot = null
            takingPhoto = false
            captureError = true
            return
        }
        val compact = data?.compactPhotos == true
        val file = draft(target)
        viewModelScope.launch {
            val written = withContext(Dispatchers.IO) {
                val stored = if (compact && bitmap.height > 800) bitmap.scale(560, 800) else bitmap
                try {
                    runCatching {
                        if (!shot.get()) return@runCatching
                        drafts.mkdirs()
                        file.writeAtomically { output ->
                            if (!stored.compress(Bitmap.CompressFormat.JPEG, if (compact) 60 else 80, output)) {
                                throw IOException("JPEG compression failed")
                            }
                        }
                    }
                } finally {
                    if (stored !== bitmap) stored.recycle()
                    bitmap.recycle()
                    if (!shot.get()) file.delete()
                }
            }
            if (pendingShot !== shot) return@launch
            pendingShot = null
            takingPhoto = false
            if (written.isSuccess && checkCaptureDay(target)) {
                review = file
            } else {
                captureError = written.isFailure
            }
        }
    }

    fun discardReview() {
        if (saving) return
        val photo = review ?: return
        review = null
        captureError = false
        // A new target ID prevents a slow discard or late camera callback from touching the next draft.
        capture?.let { target ->
            updateCapture(CaptureTarget(target.kind, target.day, target.time, target.zone, target.retake))
        }
        viewModelScope.launch(Dispatchers.IO) { photo.delete() }
    }

    fun cancelCapture() {
        if (saving) return
        capture?.takeUnless { it.retake }?.let { captureFeedback = CaptureFeedback(it.day, it.kind) }
        closeCapture()
    }

    private fun closeCapture() {
        if (saving) return
        pendingShot?.set(false)
        pendingShot = null
        takingPhoto = false
        captureError = false
        val photo = capture?.let(::draft)
        review = null
        updateCapture(null)
        if (photo != null) viewModelScope.launch(Dispatchers.IO) { photo.delete() }
    }

    fun usePhoto() {
        val target = capture ?: return
        val file = review ?: return
        if (!checkCaptureDay(target)) return
        val previous = data ?: return
        save("Không lưu được ảnh. Thử lại nhé.", {
            store.saveCapture(target, file, receipt(target))
        }) {
            if (target.retake) mediaRevision++ else captureFeedback = CaptureFeedback(target.day, target.kind, previous)
            closeCapture()
        }
    }

    fun save(message: String, operation: () -> AttendanceData, onSuccess: () -> Unit = {}) {
        if (saving || !canWrite) return
        saving = true
        viewModelScope.launch {
            val result = withContext(Dispatchers.IO) { runCatching(operation) }
            saving = false
            result.onSuccess {
                data = it
                onSuccess()
            }.onFailure {
                if (it is CaptureDayChanged) {
                    closeCapture()
                    error = "Đã sang ngày mới. Hãy mở lại Hôm nay để chấm công cho ngày hiện tại."
                } else error = message
            }
        }
    }

    fun prune(now: Instant, zone: ZoneId) {
        viewModelScope.launch {
            val result = withContext(Dispatchers.IO) { runCatching { store.pruneExpiredPhotos(now, zone) } }
            result.onSuccess { if (it) mediaRevision++ }.onFailure {
                mediaRevision++
                error = "Không xoá được một số ảnh cũ."
            }
        }
    }

    fun finishCaptureAnimation() {
        captureFeedback = null
    }

    fun reportError(message: String) {
        error = message
    }

    fun dismissError() {
        error = null
    }

    fun dismissRecovery() {
        recoveryMessage = null
    }

    override fun onCleared() {
        pendingShot?.set(false)
    }

    private fun draft(target: CaptureTarget) = File(drafts, "${target.id}.jpg")
    private fun receipt(target: CaptureTarget) = File(drafts, "${target.id}.committing")

    private fun updateCapture(target: CaptureTarget?) {
        capture = target
        savedState["capture"] = target?.save()
    }
}
