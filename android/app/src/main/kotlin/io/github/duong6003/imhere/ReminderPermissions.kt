package io.github.duong6003.imhere

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.LocalActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.core.content.edit
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import io.github.duong6003.imhere.ui.GlassAction
import io.github.duong6003.imhere.ui.LocalSky
import io.github.duong6003.imhere.ui.SkyText
import io.github.duong6003.imhere.ui.skyCard

internal fun Activity.canAskForNotifications(): Boolean = Build.VERSION.SDK_INT >= 33 &&
    !ReminderAccess.read(this).notifications &&
    (!notificationPrompted || shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS))

internal var Context.notificationPrompted: Boolean
    get() = getSharedPreferences("notification_permission", Context.MODE_PRIVATE).getBoolean("prompted", false)
    set(value) = getSharedPreferences("notification_permission", Context.MODE_PRIVATE).edit { putBoolean("prompted", value) }

internal class ReminderPermissions(
    val access: ReminderAccess,
    val requestNotifications: () -> Unit,
    val setAlarm: (Boolean) -> Unit,
)

@Composable
internal fun rememberReminderPermissions(onAlarmChange: (Boolean) -> Unit): ReminderPermissions {
    val activity = checkNotNull(LocalActivity.current)
    val app = activity.application as ImHereApplication
    val setAlarm by rememberUpdatedState(onAlarmChange)
    var access by remember { mutableStateOf(ReminderAccess.read(activity)) }
    var askExact by rememberSaveable { mutableStateOf(false) }
    var enableAfterSettings by rememberSaveable { mutableStateOf(false) }
    var enableAfterNotification by rememberSaveable { mutableStateOf(false) }

    fun checkExact() {
        if (access.exact) setAlarm(true) else askExact = true
    }

    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) {
        access = ReminderAccess.read(activity)
        if (enableAfterSettings) {
            enableAfterSettings = false
            if (access.notifications && access.exact) setAlarm(true)
        }
        app.refreshReminders()
    }
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        access = ReminderAccess.read(activity)
        if (granted && enableAfterNotification) checkExact()
        enableAfterNotification = false
        app.refreshReminders()
    }
    fun requestNotifications(forAlarm: Boolean) {
        if (Build.VERSION.SDK_INT < 33 || !activity.canAskForNotifications()) return
        enableAfterNotification = forAlarm
        activity.notificationPrompted = true
        launcher.launch(Manifest.permission.POST_NOTIFICATIONS)
    }
    if (askExact) {
        AlertDialog(
            onDismissRequest = { askExact = false },
            text = { Text("Cần quyền Chuông báo & lời nhắc để reo đúng phút.") },
            confirmButton = {
                TextButton(onClick = {
                    askExact = false
                    if (Build.VERSION.SDK_INT >= 31) {
                        enableAfterSettings = activity.openReminderSettings(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                    }
                }) { Text("Mở Cài đặt") }
            },
            dismissButton = { TextButton(onClick = { askExact = false }) { Text("Để sau") } },
        )
    }
    return ReminderPermissions(access, { requestNotifications(false) }) { value ->
        if (!value) setAlarm(false)
        else if (access.notifications) checkExact()
        else requestNotifications(true)
    }
}

@Composable
internal fun ReminderPermissionBanner(access: ReminderAccess) {
    val context = LocalContext.current
    val sky = LocalSky.current
    val title: String
    val description: String
    val button: String
    val action: String
    when {
        !access.notifications -> {
            title = "Thông báo đang tắt"
            description = "Bật thông báo trong Cài đặt để imin nhắc giờ vào và tan làm."
            button = "Mở Cài đặt"
            action = Settings.ACTION_APP_NOTIFICATION_SETTINGS
        }
        Build.VERSION.SDK_INT >= 31 && !access.exact -> {
            title = "Chưa bật báo đúng phút"
            description = "Cho phép “Chuông báo & lời nhắc” để lời nhắc kêu đúng giờ, không bị trễ khi máy ngủ."
            button = "Cho phép"
            action = Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM
        }
        !access.alarmChannel -> {
            title = "Kênh báo thức đang tắt"
            description = "Các lần nhắc lại đang dùng thông báo thường."
            button = "Mở Cài đặt"
            action = Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS
        }
        else -> return
    }
    Column(Modifier.fillMaxWidth().skyCard(20.dp).padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(title, style = SkyText.headline, color = sky.ink)
        Text(description, style = SkyText.footnote, color = sky.inkSecondary)
        GlassAction(button, { context.openReminderSettings(action) }, Modifier.fillMaxWidth(), primary = !access.notifications)
    }
}

@Composable
internal fun FullScreenPermissionLink() {
    if (Build.VERSION.SDK_INT < 34) return
    val context = LocalContext.current
    Box(
        Modifier.fillMaxWidth().heightIn(min = 48.dp).clickable(role = Role.Button) {
            context.openReminderSettings(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT)
        }.padding(horizontal = 20.dp, vertical = 6.dp),
        contentAlignment = Alignment.CenterStart,
    ) {
        Text("Bật hiện toàn màn hình khi khoá máy", style = SkyText.footnote, color = LocalSky.current.accentText)
    }
}

private fun Context.openReminderSettings(action: String): Boolean {
    val intent = Intent(action)
    when (action) {
        Settings.ACTION_APP_NOTIFICATION_SETTINGS -> intent.putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS -> intent.putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            .putExtra(Settings.EXTRA_CHANNEL_ID, ReminderScheduler.ALARMS)
        else -> intent.data = Uri.fromParts("package", packageName, null)
    }
    return runCatching { startActivity(intent) }.isSuccess
}
