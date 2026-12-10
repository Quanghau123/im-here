import { isDue, streak } from './streakRules.ts';
import { addDays, dayKeyForDate, startOfDay, type AttendanceData } from './types.ts';

export const REMINDER_ID_PREFIX = 'imhere.reminder.';

export interface PlannedReminder {
  id: string;
  fireDate: Date;
  body: string;
}

export function planReminders(data: AttendanceData, now: Date, days = 14): PlannedReminder[] {
  if (days <= 0) return [];
  const todayStart = startOfDay(now);
  const reminders: PlannedReminder[] = [];

  if (data.remindersOn) {
    const currentStreak = streak(data, now);
    const body =
      currentStreak > 0
        ? `Streak ${currentStreak} ngày đang chờ bạn đó.`
        : 'Chưa thấy bạn đâu, giữ thẻ để có mặt nhé.';

    for (let offset = 0; offset < days; offset++) {
      const day = addDays(todayStart, offset);
      const key = dayKeyForDate(day);
      if (!isDue(data, day) || data.checkins[key]) continue;
      const fireDate = new Date(
        day.getFullYear(),
        day.getMonth(),
        day.getDate(),
        data.workStartHour,
        data.workStartMinute,
        0,
        0
      );
      if (fireDate.getTime() > now.getTime()) {
        reminders.push({
          id: `${REMINDER_ID_PREFIX}${key}`,
          fireDate,
          body,
        });
      }
    }
  }

  if (data.checkoutRemindersOn) {
    const todayKey = dayKeyForDate(now);
    const todayCheckIn = data.checkins[todayKey];
    if (todayCheckIn && !todayCheckIn.checkOut) {
      const fireDate = new Date(
        todayStart.getFullYear(),
        todayStart.getMonth(),
        todayStart.getDate(),
        data.workEndHour,
        data.workEndMinute,
        0,
        0
      );
      if (fireDate.getTime() > now.getTime()) {
        reminders.push({
          id: `${REMINDER_ID_PREFIX}out.${todayKey}`,
          fireDate,
          body: 'Tới giờ về rồi, giữ thẻ để ra về nhé.',
        });
      }
    }
  }

  return reminders.sort((a, b) => a.fireDate.getTime() - b.fireDate.getTime());
}
