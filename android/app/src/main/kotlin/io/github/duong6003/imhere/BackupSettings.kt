package io.github.duong6003.imhere

import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import io.github.duong6003.imhere.BackupWorkflow.State
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.SkyText
import kotlinx.coroutines.delay
import java.time.Instant
import java.time.ZoneId

@Composable
internal fun rememberBackupActions(backup: BackupWorkflow): () -> Unit {
    val context = LocalContext.current
    val haptic = LocalHapticFeedback.current
    val export = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/octet-stream")) { uri ->
        backup.finishExport(uri) {
            haptic.performHapticFeedback(HapticFeedbackType.Confirm)
            Toast.makeText(context.applicationContext, "Đã lưu bản sao lưu.", Toast.LENGTH_SHORT).show()
        }
    }
    val import = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument(), backup::finishImport)
    val openImport = {
        backup.pickImport()
        runCatching { import.launch(arrayOf("*/*")) }.onFailure { backup.pickerFailed(exporting = false) }
        Unit
    }
    val state = backup.state
    LaunchedEffect(state) {
        when (state) {
            is State.ExportReady -> {
                backup.pickExport(state.file)
                runCatching { export.launch(state.file.name) }.onFailure { backup.pickerFailed(exporting = true) }
            }
            is State.Restored -> haptic.performHapticFeedback(HapticFeedbackType.Confirm)
            is State.Failed -> haptic.performHapticFeedback(HapticFeedbackType.Reject)
            else -> Unit
        }
    }

    when (state) {
        is State.Confirm -> {
            val summary = state.summary
            fun date(key: String?) = key?.split('-')?.reversed()?.joinToString("/") ?: "—"
            val description = if (summary.presentDayCount == 0) "Bản sao lưu này chưa có ngày có mặt nào, chỉ gồm cài đặt."
            else "Bản sao lưu gồm ${summary.presentDayCount} ngày có mặt, từ ${date(summary.firstDay)} đến ${date(summary.lastDay)}."
            val destructive = if (LocalSky.current.isDark) Color(0xFFFF8A80) else Color(0xFFD93025)
            AlertDialog(
                onDismissRequest = backup::dismiss,
                title = { Text("Khôi phục bản sao lưu?") },
                text = { Text("$description Toàn bộ dữ liệu hiện tại trên máy sẽ bị thay thế và không thể hoàn tác.") },
                confirmButton = { TextButton(onClick = backup::restore) { Text("Khôi phục và thay dữ liệu", color = destructive) } },
                dismissButton = { TextButton(onClick = backup::dismiss) { Text("Huỷ") } },
            )
        }
        is State.Restored -> AlertDialog(
            onDismissRequest = backup::dismiss,
            title = { Text("Đã khôi phục dữ liệu") },
            text = { Text(if (state.count == 0) "Đã khôi phục toàn bộ cài đặt từ bản sao lưu."
                else "Đã khôi phục ${state.count} ngày có mặt cùng toàn bộ ảnh, video và cài đặt của bạn.") },
            confirmButton = { TextButton(onClick = backup::dismiss) { Text("Xong") } },
        )
        is State.Failed -> AlertDialog(
            onDismissRequest = backup::dismiss,
            title = { Text(when {
                state.invalid -> "Tệp sao lưu không hợp lệ"
                state.exporting -> "Chưa sao lưu được"
                else -> "Chưa khôi phục được"
            }) },
            text = { Text(state.reason.message) },
            confirmButton = {
                if (state.invalid) TextButton(onClick = openImport) { Text("Chọn tệp khác") }
                else TextButton(onClick = backup::dismiss) { Text("Đóng") }
            },
            dismissButton = if (state.invalid) ({ TextButton(onClick = backup::dismiss) { Text("Đóng") } }) else null,
        )
        else -> Unit
    }
    return openImport
}

@Composable
internal fun BackupSettingsSection(backup: BackupWorkflow, enabled: Boolean, onPickImport: () -> Unit) {
    val last = backup.lastBackup
    val label by produceState(lastBackupLabel(last, Instant.now(), ZoneId.systemDefault()), last) {
        while (true) {
            value = lastBackupLabel(last, Instant.now(), ZoneId.systemDefault())
            delay(60_000)
        }
    }
    val sky = LocalSky.current
    SettingsSection(
        "Sao lưu & khôi phục",
        "Lưu tệp sao lưu ra Google Drive hoặc bộ nhớ máy để gỡ app rồi cài lại vẫn còn đủ ảnh, video và chuỗi ngày. " +
            "Khi khôi phục, toàn bộ dữ liệu hiện tại trên máy sẽ được thay bằng bản sao lưu.",
    ) {
        val row = Modifier.fillMaxWidth().heightIn(min = 52.dp).padding(horizontal = 20.dp, vertical = 8.dp)
        if (LocalDensity.current.fontScale >= 1.4f) {
            Column(row, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text("Lần sao lưu cuối", style = SkyText.body)
                Text(label, color = sky.inkSecondary, style = SkyText.subheadline)
            }
        } else {
            Row(row, horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("Lần sao lưu cuối", Modifier.weight(1f), style = SkyText.body)
                Text(label, color = sky.inkSecondary, style = SkyText.subheadline, textAlign = TextAlign.End)
            }
        }
        SettingsDivider()
        val creating = backup.state == State.Creating
        BackupRow(
            if (creating) "Đang tạo tệp sao lưu…" else "Sao lưu dữ liệu…",
            if (creating) "Ảnh và video nhiều có thể mất vài giây." else null,
            R.drawable.ic_backup_export, enabled, creating, backup::create,
        )
        SettingsDivider()
        val inspecting = backup.state == State.Inspecting
        val restoring = backup.state == State.Restoring
        BackupRow(
            when {
                inspecting -> "Đang kiểm tra tệp…"
                restoring -> "Đang khôi phục dữ liệu…"
                else -> "Khôi phục từ tệp…"
            },
            if (restoring) "Đang chép lại ảnh và video, đừng đóng ứng dụng." else null,
            R.drawable.ic_backup_import, enabled, inspecting || restoring, onPickImport,
        )
    }
}

@Composable
private fun BackupRow(title: String, subtitle: String?, icon: Int, enabled: Boolean, loading: Boolean, onClick: () -> Unit) {
    val sky = LocalSky.current
    Row(
        Modifier.fillMaxWidth().heightIn(min = 52.dp).clickable(enabled = enabled, role = Role.Button, onClick = onClick)
            .padding(horizontal = 20.dp, vertical = 10.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(title, style = SkyText.body, color = if (loading) sky.ink else sky.accentText)
            if (subtitle != null) Text(subtitle, style = SkyText.footnote, color = sky.inkSecondary)
        }
        if (loading) CircularProgressIndicator(Modifier.size(20.dp), strokeWidth = 2.dp, color = sky.accentText)
        else Icon(painterResource(icon), null, Modifier.size(20.dp), tint = sky.accentText)
    }
}
