import * as Notifications from 'expo-notifications';
import { Platform } from 'react-native';
import { planReminders, REMINDER_ID_PREFIX } from '../core/reminders.ts';
import type { AttendanceData } from '../core/types.ts';

Notifications.setNotificationHandler({
  handleNotification: async () => ({
    shouldPlaySound: true,
    shouldSetBadge: false,
    shouldShowBanner: true,
    shouldShowList: true,
  }),
});

export async function requestNotificationPermissions(): Promise<boolean> {
  if (Platform.OS === 'android') {
    await Notifications.setNotificationChannelAsync('reminders', {
      name: 'Nhắc chấm công',
      importance: Notifications.AndroidImportance.DEFAULT,
      sound: 'default',
    });
  }
  const existing = await Notifications.getPermissionsAsync();
  if (existing.granted) return true;
  const requested = await Notifications.requestPermissionsAsync();
  return requested.granted;
}

export async function rescheduleReminders(data: AttendanceData, now: Date = new Date()): Promise<void> {
  try {
    const scheduled = await Notifications.getAllScheduledNotificationsAsync();
    for (const item of scheduled) {
      if (item.identifier.startsWith(REMINDER_ID_PREFIX)) {
        await Notifications.cancelScheduledNotificationAsync(item.identifier);
      }
    }

    const perms = await Notifications.getPermissionsAsync();
    if (!perms.granted) return;

    const planned = planReminders(data, now, 14);
    for (const reminder of planned) {
      await Notifications.scheduleNotificationAsync({
        identifier: reminder.id,
        content: {
          title: 'imin',
          body: reminder.body,
          sound: 'default',
          ...(Platform.OS === 'android' ? { channelId: 'reminders' } : {}),
        },
        trigger: {
          type: Notifications.SchedulableTriggerInputTypes.DATE,
          date: reminder.fireDate,
        },
      });
    }
  } catch {
    // Ignore scheduling errors on simulators or when permission is revoked.
  }
}
