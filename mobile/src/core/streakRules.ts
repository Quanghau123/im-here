import {
  addDays,
  dateForDayKey,
  dayKeyForDate,
  startOfDay,
  weekdayOf,
  type AttendanceData,
  type CheckIn,
} from './types.ts';

const MAX_LOOKBACK_DAYS = 3650;

export function isDue(data: AttendanceData, day: Date): boolean {
  const key = dayKeyForDate(day);
  if (data.offDays.includes(key)) return false;
  return data.workDays.includes(weekdayOf(day)) || data.overtimeDays.includes(key);
}

export function streak(data: AttendanceData, today: Date): number {
  const todayStart = startOfDay(today);
  let count = 0;
  for (let offset = 0; offset < MAX_LOOKBACK_DAYS; offset++) {
    const day = addDays(todayStart, -offset);
    const key = dayKeyForDate(day);
    if (data.checkins[key]) {
      count += 1;
    } else if (offset > 0 && isDue(data, day)) {
      break;
    }
  }
  return count;
}

export function bestStreak(data: AttendanceData, today: Date): number {
  const todayStart = startOfDay(today);
  const dates = Object.keys(data.checkins)
    .map(dateForDayKey)
    .filter((d): d is Date => d !== null)
    .sort((a, b) => a.getTime() - b.getTime());

  if (dates.length === 0) return 0;
  const earliest = dates[0];
  const span = Math.round((todayStart.getTime() - earliest.getTime()) / 86_400_000);
  if (span < 0) return 0;

  let best = 0;
  let run = 0;
  const startOffset = Math.min(span, MAX_LOOKBACK_DAYS - 1);
  for (let offset = startOffset; offset >= 0; offset--) {
    const day = addDays(todayStart, -offset);
    if (data.checkins[dayKeyForDate(day)]) {
      run += 1;
      best = Math.max(best, run);
    } else if (offset > 0 && isDue(data, day)) {
      run = 0;
    }
  }
  return best;
}

export function minutesFromStart(time: Date, data: AttendanceData): number {
  const minuteOfDay = time.getHours() * 60 + time.getMinutes();
  return minuteOfDay - (data.workStartHour * 60 + data.workStartMinute);
}

export function averageArrival(
  data: AttendanceData,
  inMonthOf: Date
): { hour: number; minute: number } | null {
  const targetYear = inMonthOf.getFullYear();
  const targetMonth = inMonthOf.getMonth();
  let total = 0;
  let count = 0;

  for (const [key, checkIn] of Object.entries(data.checkins)) {
    const day = dateForDayKey(key);
    if (!day || day.getFullYear() !== targetYear || day.getMonth() !== targetMonth) continue;
    const t = new Date(checkIn.time);
    total += t.getHours() * 60 + t.getMinutes();
    count += 1;
  }

  if (count === 0) return null;
  const avg = Math.round(total / count);
  return { hour: Math.floor(avg / 60), minute: avg % 60 };
}

export function workedMinutes(checkIn: CheckIn): number | null {
  if (!checkIn.checkOut) return null;
  const inTime = new Date(checkIn.time).getTime();
  const outTime = new Date(checkIn.checkOut.time).getTime();
  return Math.max(0, Math.floor((outTime - inTime) / 60_000));
}

export function averageWorkedMinutes(data: AttendanceData, inMonthOf: Date): number | null {
  const targetYear = inMonthOf.getFullYear();
  const targetMonth = inMonthOf.getMonth();
  let total = 0;
  let count = 0;

  for (const [key, checkIn] of Object.entries(data.checkins)) {
    const day = dateForDayKey(key);
    if (!day || day.getFullYear() !== targetYear || day.getMonth() !== targetMonth) continue;
    const mins = workedMinutes(checkIn);
    if (mins === null) continue;
    total += mins;
    count += 1;
  }

  if (count === 0) return null;
  return Math.round(total / count);
}

export function weekWorkedMinutes(data: AttendanceData, weekOf: Date, now: Date): number {
  const refStart = startOfDay(weekOf);
  const todayStart = startOfDay(now);
  const mondayOffset = (weekdayOf(refStart) + 5) % 7;
  const weekStart = addDays(refStart, -mondayOffset);

  let total = 0;
  for (let offset = 0; offset < 7; offset++) {
    const day = addDays(weekStart, offset);
    if (day.getTime() > todayStart.getTime()) break;
    const key = dayKeyForDate(day);
    const checkIn = data.checkins[key];
    if (!checkIn) continue;
    const worked = workedMinutes(checkIn);
    if (worked !== null) {
      total += worked;
    } else if (day.getTime() === todayStart.getTime()) {
      const inTime = new Date(checkIn.time).getTime();
      total += Math.max(0, Math.floor((now.getTime() - inTime) / 60_000));
    }
  }
  return total;
}

export function monthAttendance(
  data: AttendanceData,
  monthOf: Date,
  today: Date
): { present: number; required: number } {
  const todayStart = startOfDay(today);
  const earliest = Object.keys(data.checkins)
    .map(dateForDayKey)
    .filter((d): d is Date => d !== null && d.getTime() <= todayStart.getTime())
    .sort((a, b) => a.getTime() - b.getTime())[0];

  if (!earliest) return { present: 0, required: 0 };

  const year = monthOf.getFullYear();
  const month = monthOf.getMonth();
  const daysInMonth = new Date(year, month + 1, 0).getDate();

  let present = 0;
  let required = 0;

  for (let d = 1; d <= daysInMonth; d++) {
    const date = new Date(year, month, d, 0, 0, 0, 0);
    if (date.getTime() > todayStart.getTime()) break;
    if (date.getTime() < earliest.getTime() || !isDue(data, date)) continue;
    const isPresent = Boolean(data.checkins[dayKeyForDate(date)]);
    if (date.getTime() === todayStart.getTime() && !isPresent) continue;
    required += 1;
    if (isPresent) present += 1;
  }

  return { present, required };
}
