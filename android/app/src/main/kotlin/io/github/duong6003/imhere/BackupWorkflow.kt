package io.github.duong6003.imhere

import android.net.Uri
import androidx.core.content.edit
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import io.github.duong6003.imhere.core.AttendanceBackup
import io.github.duong6003.imhere.core.BackupException
import io.github.duong6003.imhere.core.BackupException.Reason
import io.github.duong6003.imhere.core.BackupSummary
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit

internal class BackupWorkflow(
    private val app: ImHereApplication,
    private val scope: CoroutineScope,
    private val onRestored: (AttendanceBackup.Restored) -> Unit,
) {
    sealed interface State {
        data object Creating : State
        data class ExportReady(val file: File) : State
        data class PickingExport(val file: File) : State
        data object PickingImport : State
        data object Inspecting : State
        data class Confirm(val uri: Uri, val summary: BackupSummary) : State
        data object Restoring : State
        data class Restored(val count: Int) : State
        data class Failed(val reason: Reason, val exporting: Boolean) : State {
            val invalid = reason in setOf(Reason.NotIminBackup, Reason.UnsupportedVersion, Reason.Damaged, Reason.BackupChanged)
        }
    }

    private val prefs = app.getSharedPreferences("backup", android.content.Context.MODE_PRIVATE)
    private val store = app.attendanceStore
    private val resolver = app.contentResolver

    var state by mutableStateOf<State?>(null)
        private set
    var lastBackup by mutableStateOf(prefs.getLong("last_backup", 0).takeIf { it != 0L }?.let(Instant::ofEpochMilli))
        private set
    val busy get() = state != null

    fun create() {
        if (busy) return
        state = State.Creating
        scope.launch {
            val created = withContext(Dispatchers.IO) {
                runCatching {
                    val directory = java.nio.file.Files.createTempDirectory(app.cacheDir.toPath(), "imin-backup-").toFile()
                    val file = File(directory, "imin-${LocalDate.now()}.iminbackup")
                    try {
                        store.createBackup(file, VisualPreferences.load(app.visualPreferences).backup())
                        file
                    } catch (error: Exception) {
                        directory.deleteRecursively()
                        throw error
                    }
                }
            }
            state = created.fold({ State.ExportReady(it) }, { failure(it, Reason.CannotCreate) })
        }
    }

    fun pickExport(file: File) {
        state = State.PickingExport(file)
    }

    fun finishExport(uri: Uri?, onSuccess: () -> Unit) {
        val file = (state as? State.PickingExport)?.file ?: return
        state = State.Creating
        scope.launch {
            val saved = withContext(Dispatchers.IO) {
                runCatching {
                    try {
                        if (uri != null) {
                            val output = resolver.openOutputStream(uri) ?: throw BackupException(Reason.CannotCreate)
                            output.use { target -> file.inputStream().use { it.copyTo(target) } }
                        }
                    } finally {
                        file.parentFile?.deleteRecursively()
                    }
                }
            }
            state = saved.exceptionOrNull()?.let { failure(it, Reason.CannotCreate) }
            if (uri != null && saved.isSuccess) {
                val now = Instant.now()
                prefs.edit { putLong("last_backup", now.toEpochMilli()) }
                lastBackup = now
                onSuccess()
            }
        }
    }

    fun pickImport() {
        state = State.PickingImport
    }

    fun finishImport(uri: Uri?) {
        if (state != State.PickingImport) return
        if (uri == null) {
            state = null
            return
        }
        state = State.Inspecting
        scope.launch {
            val result = withContext(Dispatchers.IO) {
                runCatching { open(uri).buffered().use(AttendanceBackup::inspect) }
            }
            state = result.fold({ State.Confirm(uri, it) }, { failure(it, Reason.CannotRead) })
        }
    }

    fun restore() {
        val selection = state as? State.Confirm ?: return
        state = State.Restoring
        scope.launch {
            val result = withContext(Dispatchers.IO) {
                runCatching {
                    store.restoreBackup(selection.summary, VisualPreferences.load(app.visualPreferences).backup()) {
                        open(selection.uri)
                    }
                }
            }
            state = result.fold({
                onRestored(it)
                State.Restored(selection.summary.presentDayCount)
            }, { failure(it, Reason.CannotRestore) })
        }
    }

    fun dismiss() {
        state = null
    }

    fun pickerFailed(exporting: Boolean) {
        val file = (state as? State.PickingExport)?.file
        if (file != null) scope.launch(Dispatchers.IO) { file.parentFile?.deleteRecursively() }
        state = State.Failed(if (exporting) Reason.CannotCreate else Reason.CannotRead, exporting)
    }

    private fun open(uri: Uri) = try {
        resolver.openInputStream(uri) ?: throw BackupException(Reason.CannotRead)
    } catch (error: Exception) {
        throw BackupException(Reason.CannotRead, error)
    }

    private fun failure(error: Throwable, default: Reason) =
        State.Failed((error as? BackupException)?.reason ?: default, exporting = default == Reason.CannotCreate)
}

internal fun lastBackupLabel(last: Instant?, now: Instant, zone: ZoneId): String {
    if (last == null) return "Chưa sao lưu lần nào"
    if (last <= now && ChronoUnit.SECONDS.between(last, now) < 60) return "Vừa xong"
    val date = last.atZone(zone).toLocalDate()
    val days = ChronoUnit.DAYS.between(date, now.atZone(zone).toLocalDate())
    return when (days) {
        0L -> "Hôm nay"
        1L -> "Hôm qua"
        in 2L..364L -> "$days ngày trước"
        else -> date.format(backupDateFormat)
    }
}

internal val backupDateFormat: DateTimeFormatter = DateTimeFormatter.ofPattern("dd/MM/uuuu")
