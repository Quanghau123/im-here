package io.github.duong6003.imhere

import android.Manifest
import android.annotation.SuppressLint
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.edit
import androidx.core.net.toUri
import io.github.duong6003.imhere.core.AttendanceData
import io.github.duong6003.imhere.core.PlannedReminder
import io.github.duong6003.imhere.core.ReminderPlanner
import io.github.duong6003.imhere.core.dayKey
import java.time.Instant
import java.time.ZoneId

internal class ReminderScheduler(private val context: Context) {
    private val alarms = context.getSystemService(AlarmManager::class.java)
    private val notifications = context.getSystemService(NotificationManager::class.java)
    private val pending = context.getSharedPreferences("reminder_schedule", Context.MODE_PRIVATE)

    fun createChannels() {
        notifications.createNotificationChannels(listOf(
            NotificationChannel(REMINDERS, "Nhắc giờ làm", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Nhắc đúng giờ vào làm và tan làm khi bạn chưa chụp."
                enableVibration(true)
            },
            NotificationChannel(ALARMS, "Báo thức nhắc lại", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Reo như báo thức khi đã trễ mốc chấm công."
                enableVibration(true)
                setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM), AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
            },
        ))
    }

    fun reschedule(data: AttendanceData, now: Instant, zone: ZoneId, reset: Boolean = false) {
        val access = ReminderAccess.read(context)
        val rollover = PendingIntent.getBroadcast(context, 0, Intent(context, ReminderReceiver::class.java)
            .setAction(ROLLOVER), PendingIntent.FLAG_IMMUTABLE)
        if (access.notifications && (data.remindersOn || data.checkoutRemindersOn)) {
            val midnight = now.atZone(zone).toLocalDate().plusDays(1).atStartOfDay(zone).toInstant()
            alarms.set(AlarmManager.RTC, midnight.toEpochMilli(), rollover)
        } else alarms.cancel(rollover)
        val old = pending.all
        val validToday = remindersForDelivery(data, now, zone)
        val desired = if (!access.notifications) emptyList() else
            ReminderPlanner.plan(data, now, zone).filter { it.attendanceDay == zone.dayKey(it.fireDate) } + validToday.filter {
                !reset && it.fireDate <= now && old[it.id] == it.fireDate.toEpochMilli()
            }
        val future = desired.associateBy { it.id }
        (old.keys - future.keys).forEach { cancelScheduled(it) }
        desired.filter { it.fireDate > now }.forEach { schedule(it, access.exact, access.alarmChannel) }
        pending.edit {
            clear()
            desired.forEach { putLong(it.id, it.fireDate.toEpochMilli()) }
        }
        val valid = validToday.associateBy { it.id }
        notifications.activeNotifications.filter { active ->
            if (active.id != NOTIFICATION_ID) return@filter false
            val reminder = valid[active.tag]
            !access.notifications || reminder == null || (active.notification.category == Notification.CATEGORY_ALARM &&
                (!reminder.usesAlarm || !access.exact || !access.alarmChannel))
        }.forEach { notifications.cancel(it.tag, it.id) }
    }

    fun deliver(id: String, fireMillis: Long, data: AttendanceData, now: Instant, zone: ZoneId) {
        if (pending.getLong(id, -1) != fireMillis || now.toEpochMilli() < fireMillis) return
        cancelScheduled(id)
        pending.edit { remove(id) }
        val reminder = remindersForDelivery(data, now, zone).firstOrNull {
            it.id == id && it.fireDate.toEpochMilli() == fireMillis
        } ?: return
        val access = ReminderAccess.read(context)
        if (access.notifications) post(reminder, reminder.usesAlarm && access.exact && access.alarmChannel, access.fullScreen)
    }

    @SuppressLint("ScheduleExactAlarm")
    private fun schedule(reminder: PlannedReminder, exact: Boolean, alarmChannel: Boolean) {
        val millis = reminder.fireDate.toEpochMilli()
        val fallback = trigger(reminder.id, FALLBACK, millis)
        // Android deletes exact alarms on revocation without sending a revocation broadcast.
        // The inexact copy survives and is cancelled as soon as the exact copy is delivered.
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, millis + if (exact) 60_000L else 0L, fallback)
        val preciseIntent = trigger(reminder.id, FIRE, millis)
        if (!exact) {
            alarms.cancel(preciseIntent)
            return
        }
        try {
            if (reminder.usesAlarm && alarmChannel) {
                val show = activityIntent(AppDestination.Today, reminder.id)
                alarms.setAlarmClock(AlarmManager.AlarmClockInfo(millis, show), preciseIntent)
            } else {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, millis, preciseIntent)
            }
        } catch (_: SecurityException) {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, millis, fallback)
        }
    }

    private fun cancelScheduled(id: String) {
        listOf(FIRE, FALLBACK).forEach { action ->
            val intent = PendingIntent.getBroadcast(context, 0, broadcast(action, id),
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE)
            if (intent != null) {
                alarms.cancel(intent)
                intent.cancel()
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun post(reminder: PlannedReminder, alarm: Boolean, fullScreen: Boolean) {
        val id = reminder.id
        val builder = Notification.Builder(context, if (alarm) ALARMS else REMINDERS)
            .setSmallIcon(R.drawable.ic_stat_imin)
            .setContentTitle(if (alarm) reminder.alarmTitle else "imin")
            .setContentText(reminder.body)
            .setStyle(Notification.BigTextStyle().bigText(reminder.body))
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setAutoCancel(true)
            .setContentIntent(activityIntent(AppDestination.Today, id))
            .setCategory(if (alarm) Notification.CATEGORY_ALARM else Notification.CATEGORY_REMINDER)
            .addAction(Notification.Action.Builder(null, if (alarm) "Mở camera" else "Chụp ngay",
                activityIntent(AppDestination.Capture, id)).build())
        if (alarm) {
            val stop = PendingIntent.getBroadcast(context, 0, broadcast(STOP, id), FLAGS)
            builder.addAction(Notification.Action.Builder(null, "Tắt", stop).build())
            if (fullScreen) {
                val screen = Intent(context, AlarmActivity::class.java).setData("imin-alarm:$id".toUri())
                    .putExtra(EXTRA_TAG, id).putExtra(EXTRA_TITLE, reminder.alarmTitle)
                    .putExtra(EXTRA_BODY, reminder.body)
                builder.setFullScreenIntent(PendingIntent.getActivity(context, 0, screen, FLAGS), true)
            }
        }
        notifications.activeNotifications.filter { it.id == NOTIFICATION_ID && it.tag != id }
            .forEach { notifications.cancel(it.tag, it.id) }
        notifications.notify(id, NOTIFICATION_ID, builder.build().apply {
            if (alarm) flags = flags or Notification.FLAG_INSISTENT
        })
    }

    fun dismiss(tag: String?) {
        if (tag?.startsWith(ReminderPlanner.idPrefix) == true) notifications.cancel(tag, NOTIFICATION_ID)
    }

    fun isRinging(tag: String) = notifications.activeNotifications.any {
        it.id == NOTIFICATION_ID && it.tag == tag
    }

    private fun activityIntent(destination: AppDestination, tag: String) = PendingIntent.getActivity(
        context, 31 * tag.hashCode() + destination.ordinal,
        destination.intent(context).putExtra(EXTRA_TAG, tag), FLAGS,
    )

    private fun trigger(id: String, action: String, millis: Long) = PendingIntent.getBroadcast(
        context, 0, broadcast(action, id).putExtra(EXTRA_TIME, millis), FLAGS,
    )

    private fun broadcast(action: String, id: String) = Intent(context, ReminderReceiver::class.java)
        .setAction(action).setData(Uri.fromParts("imin-reminder", id, null))

    companion object {
        const val REMINDERS = "imhere_reminders"
        const val ALARMS = "imhere_alarms"
        const val EXTRA_TAG = "reminder_tag"
        const val EXTRA_TITLE = "reminder_title"
        const val EXTRA_BODY = "reminder_body"
        const val EXTRA_TIME = "fire_millis"
        const val ROLLOVER = "io.github.duong6003.imhere.REMINDER_ROLLOVER"
        const val FIRE = "io.github.duong6003.imhere.REMIND"
        const val FALLBACK = "io.github.duong6003.imhere.REMIND_FALLBACK"
        const val STOP = "io.github.duong6003.imhere.STOP_REMINDER"
        private const val NOTIFICATION_ID = 314
        private const val FLAGS = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    }
}

internal data class ReminderAccess(val notifications: Boolean, val exact: Boolean, val fullScreen: Boolean, val alarmChannel: Boolean) {
    companion object {
        fun read(context: Context): ReminderAccess {
            val notificationManager = context.getSystemService(NotificationManager::class.java)
            return ReminderAccess(
                NotificationManagerCompat.from(context).areNotificationsEnabled() &&
                    (Build.VERSION.SDK_INT < 33 || ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
                        PackageManager.PERMISSION_GRANTED),
                Build.VERSION.SDK_INT < 31 || context.getSystemService(AlarmManager::class.java).canScheduleExactAlarms(),
                Build.VERSION.SDK_INT < 34 || notificationManager.canUseFullScreenIntent(),
                notificationManager.getNotificationChannel(ReminderScheduler.ALARMS)?.importance != NotificationManager.IMPORTANCE_NONE,
            )
        }
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext as ImHereApplication
        val id = intent.data?.schemeSpecificPart
        when (intent.action) {
            ReminderScheduler.STOP -> app.reminders.dismiss(id)
            ReminderScheduler.FIRE, ReminderScheduler.FALLBACK -> {
                if (id != null) app.runBackground(goAsync()) {
                    app.reminders.deliver(id, intent.getLongExtra(ReminderScheduler.EXTRA_TIME, -1),
                        app.attendanceStore.read(), Instant.now(), ZoneId.systemDefault())
                }
            }
            UPDATE_WIDGET -> app.refreshWidget(goAsync())
            ReminderScheduler.ROLLOVER -> app.refreshReminders(broadcast = goAsync())
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED, Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED, AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED -> {
                app.refreshReminders(reset = true, broadcast = goAsync())
                app.refreshWidget()
            }
        }
    }
}
