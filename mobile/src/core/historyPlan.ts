import * as DayText from './dayText.ts';
import { averageArrival, averageWorkedMinutes, isDue, monthAttendance } from './streakRules.ts';
import { dateForDayKey, dayKeyForDate, startOfDay, weekdayOf, type AttendanceData, type CheckIn } from './types.ts';

export type HistoryDayKind =
  | { type: 'photo'; checkIn: CheckIn }
  | { type: 'off' }
  | { type: 'missed' }
  | { type: 'nonWork' }
  | { type: 'today' }
  | { type: 'future' };

export interface HistoryDay {
  key: string;
  day: number;
  kind: HistoryDayKind;
}

export interface HistoryMonth {
  id: string;
  year: number;
  month: number; // 1..12
  title: string;
  leadingBlanks: number;
  days: HistoryDay[];
  presentDays: number;
  requiredDays: number;
  isCurrentMonth: boolean;
  attendanceRatio: number;
  showsFullMonthStamp: boolean;
}

export interface HistorySummary {
  month: number;
  presentDays: number;
  requiredDays: number;
  averageArrivalHour: number | null;
  averageArrivalMinute: number | null;
  averageWorkedMinutes: number | null;
  earlyAverageMinutes: number | null;
  attendanceRatio: number;
  averageArrivalText: string;
  averageWorkedText: string;
  earlyBadgeText: string | null;
}

const MAX_MONTHS = 120;

function mondayBasedColumn(date: Date): number {
  return (weekdayOf(date) + 5) % 7;
}

export function buildHistorySummary(data: AttendanceData, today: Date): HistorySummary {
  const todayStart = startOfDay(today);
  const month = todayStart.getMonth() + 1;
  const attendance = monthAttendance(data, todayStart, todayStart);
  const avgArrival = averageArrival(data, todayStart);
  const avgWorked = averageWorkedMinutes(data, todayStart);

  let earlyAverageMinutes: number | null = null;
  if (avgArrival) {
    const startMins = data.workStartHour * 60 + data.workStartMinute;
    const arrMins = avgArrival.hour * 60 + avgArrival.minute;
    const diff = startMins - arrMins;
    if (diff > 0) earlyAverageMinutes = diff;
  }

  const attendanceRatio =
    attendance.required > 0
      ? Math.min(1, attendance.present / attendance.required)
      : attendance.present > 0
        ? 1
        : 0;

  return {
    month,
    presentDays: attendance.present,
    requiredDays: attendance.required,
    averageArrivalHour: avgArrival?.hour ?? null,
    averageArrivalMinute: avgArrival?.minute ?? null,
    averageWorkedMinutes: avgWorked,
    earlyAverageMinutes,
    attendanceRatio,
    averageArrivalText: avgArrival ? DayText.clock(avgArrival.hour, avgArrival.minute) : '—',
    averageWorkedText:
      avgWorked !== null ? DayText.clock(Math.floor(avgWorked / 60), avgWorked % 60) : '—',
    earlyBadgeText:
      earlyAverageMinutes !== null && earlyAverageMinutes > 0
        ? `Sớm TB ${DayText.shortDuration(earlyAverageMinutes)}`
        : null,
  };
}

export function buildHistoryMonths(data: AttendanceData, today: Date): HistoryMonth[] {
  const todayStart = startOfDay(today);
  const validDates = Object.keys(data.checkins)
    .map(dateForDayKey)
    .filter((d): d is Date => d !== null && d.getTime() <= todayStart.getTime())
    .sort((a, b) => a.getTime() - b.getTime());

  if (validDates.length === 0) return [];
  const earliest = validDates[0];

  const currentYear = todayStart.getFullYear();
  const currentMonth = todayStart.getMonth() + 1;
  const todayDay = todayStart.getDate();
  const earliestYear = earliest.getFullYear();
  const earliestMonth = earliest.getMonth() + 1;

  const result: HistoryMonth[] = [];
  let year = currentYear;
  let month = currentMonth;

  while (result.length < MAX_MONTHS && (year > earliestYear || (year === earliestYear && month >= earliestMonth))) {
    const isCurrentMonth = year === currentYear && month === currentMonth;
    const firstOfMonth = new Date(year, month - 1, 1, 0, 0, 0, 0);
    const daysInMonth = new Date(year, month, 0).getDate();
    const leadingBlanks = mondayBasedColumn(firstOfMonth);

    const lastDay = isCurrentMonth
      ? Math.min(daysInMonth, todayDay + (6 - mondayBasedColumn(todayStart)))
      : daysInMonth;

    const days: HistoryDay[] = [];
    for (let day = 1; day <= lastDay; day++) {
      const date = new Date(year, month - 1, day, 0, 0, 0, 0);
      const key = dayKeyForDate(date);
      let kind: HistoryDayKind;
      const checkIn = data.checkins[key];
      if (checkIn) {
        kind = { type: 'photo', checkIn };
      } else if (date.getTime() > todayStart.getTime()) {
        kind = { type: 'future' };
      } else if (data.offDays.includes(key)) {
        kind = { type: 'off' };
      } else if (date.getTime() === todayStart.getTime()) {
        kind = isDue(data, date) ? { type: 'today' } : { type: 'nonWork' };
      } else if (date.getTime() >= earliest.getTime() && isDue(data, date)) {
        kind = { type: 'missed' };
      } else {
        kind = { type: 'nonWork' };
      }
      days.push({ key, day, kind });
    }

    const attendance = monthAttendance(data, firstOfMonth, todayStart);
    const attendanceRatio =
      attendance.required > 0
        ? Math.min(1, attendance.present / attendance.required)
        : attendance.present > 0
          ? 1
          : 0;
    const showsFullMonthStamp =
      !isCurrentMonth &&
      leadingBlanks >= 4 &&
      attendance.required > 0 &&
      attendance.present === attendance.required;

    result.push({
      id: `${year}-${month}`,
      year,
      month,
      title: DayText.monthTitle(year, month, currentYear),
      leadingBlanks,
      days,
      presentDays: attendance.present,
      requiredDays: attendance.required,
      isCurrentMonth,
      attendanceRatio,
      showsFullMonthStamp,
    });

    if (month === 1) {
      year -= 1;
      month = 12;
    } else {
      month -= 1;
    }
  }

  return result;
}
