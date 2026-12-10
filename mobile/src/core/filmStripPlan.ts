import * as DayText from './dayText.ts';
import { isDue } from './streakRules.ts';
import { addDays, dateForDayKey, dayKeyForDate, startOfDay, weekdayOf, type AttendanceData, type CheckIn } from './types.ts';

export type FilmItem =
  | { type: 'photo'; id: string; key: string; checkIn: CheckIn; label: string }
  | { type: 'off'; id: string; key: string; label: string }
  | { type: 'missed'; id: string; key: string; label: string }
  | { type: 'today'; id: 'today' }
  | { type: 'next'; id: string; key: string; label: string };

const MAX_PAST_DAYS = 14;
const MAX_LOOKBACK = 366;
const MAX_LOOKAHEAD = 14;

export function buildFilmStripItems(data: AttendanceData, today: Date): FilmItem[] {
  const todayStart = startOfDay(today);
  const past: FilmItem[] = [];

  const earliest = Object.keys(data.checkins)
    .map(dateForDayKey)
    .filter((d): d is Date => d !== null)
    .sort((a, b) => a.getTime() - b.getTime())[0];

  if (earliest) {
    for (let offset = 1; offset <= MAX_LOOKBACK; offset++) {
      if (past.length >= MAX_PAST_DAYS) break;
      const day = addDays(todayStart, -offset);
      if (day.getTime() < earliest.getTime()) break;

      const key = dayKeyForDate(day);
      const label = DayText.shortDate(day);
      const checkIn = data.checkins[key];
      if (checkIn) {
        past.push({ type: 'photo', id: key, key, checkIn, label });
      } else if (data.offDays.includes(key)) {
        past.push({ type: 'off', id: key, key, label });
      } else if (isDue(data, day)) {
        past.push({ type: 'missed', id: key, key, label });
      }
    }
  }

  const items: FilmItem[] = [...past.reverse(), { type: 'today', id: 'today' }];

  for (let offset = 1; offset <= MAX_LOOKAHEAD; offset++) {
    const day = addDays(todayStart, offset);
    if (isDue(data, day)) {
      const key = dayKeyForDate(day);
      const label = offset === 1 ? 'Mai' : DayText.weekdayName(weekdayOf(day));
      items.push({ type: 'next', id: `next-${key}`, key, label });
      break;
    }
  }

  return items;
}
