import { addDays, dayKeyForDate, startOfDay, weekdayOf } from './types.ts';

export interface FriendStatsInputMoment {
  id: string;
  sender_id: string;
  caption: string;
  created_at: string;
}

export interface FriendStatsPerson {
  id: string;
  displayName: string;
  username: string;
}

export interface FriendDayGroup<T extends { created_at: string }> {
  dayKey: string;
  title: string; // "Ngày 11/12/2026"
  items: T[];
}

export interface FriendAttendanceSummary {
  person: FriendStatsPerson;
  totalDays: number;
  completeDays: number;
  missingAllDays: string[]; // "11/12"
  missingCheckInDays: string[]; // "11/12"
  missingCheckOutDays: string[]; // "11/12"
}

export function formatVietnameseDayBanner(date: Date): string {
  const dd = String(date.getDate()).padStart(2, '0');
  const mm = String(date.getMonth() + 1).padStart(2, '0');
  const yyyy = date.getFullYear();
  return `Ngày ${dd}/${mm}/${yyyy}`;
}

export function formatShortDayMonth(date: Date): string {
  const dd = String(date.getDate()).padStart(2, '0');
  const mm = String(date.getMonth() + 1).padStart(2, '0');
  return `${dd}/${mm}`;
}

/**
 * Group moments by local calendar day (newest day first), preserving item order within each day.
 */
export function groupMomentsByDay<T extends { created_at: string }>(items: T[]): FriendDayGroup<T>[] {
  const groups = new Map<string, { date: Date; items: T[] }>();
  for (const item of items) {
    const d = new Date(item.created_at);
    if (Number.isNaN(d.getTime())) continue;
    const key = dayKeyForDate(d);
    const existing = groups.get(key);
    if (existing) {
      existing.items.push(item);
    } else {
      groups.set(key, { date: startOfDay(d), items: [item] });
    }
  }

  return Array.from(groups.entries())
    .sort((a, b) => b[0].localeCompare(a[0]))
    .map(([dayKey, group]) => ({
      dayKey,
      title: formatVietnameseDayBanner(group.date),
      items: group.items,
    }));
}

/**
 * Compute attendance completeness for each person between startDate and endDate (inclusive).
 * - 0 moments on a day -> missingAllDays ("Chưa chấm công")
 * - 1 moment with checkout caption -> missingCheckInDays ("Thiếu chấm công vào")
 * - 1 moment without checkout caption -> missingCheckOutDays ("Quên chấm công ra")
 * - >= 2 moments -> completeDays ("Đủ vào & ra")
 */
export function computeFriendsAttendanceStats(
  people: FriendStatsPerson[],
  moments: FriendStatsInputMoment[],
  startDate: Date,
  endDate: Date,
  workdaysOnly: boolean
): FriendAttendanceSummary[] {
  const start = startOfDay(startDate);
  const end = startOfDay(endDate);
  if (end.getTime() < start.getTime()) return [];

  const daysToCheck: { key: string; label: string }[] = [];
  for (let cur = start; cur.getTime() <= end.getTime(); cur = addDays(cur, 1)) {
    const wd = weekdayOf(cur);
    if (workdaysOnly && (wd === 1 || wd === 7)) continue;
    daysToCheck.push({ key: dayKeyForDate(cur), label: formatShortDayMonth(cur) });
  }

  const byUserDay = new Map<string, FriendStatsInputMoment[]>();
  for (const m of moments) {
    const d = new Date(m.created_at);
    if (Number.isNaN(d.getTime())) continue;
    const k = `${m.sender_id}::${dayKeyForDate(d)}`;
    const list = byUserDay.get(k) ?? [];
    list.push(m);
    byUserDay.set(k, list);
  }

  return people.map((person) => {
    let completeDays = 0;
    const missingAllDays: string[] = [];
    const missingCheckInDays: string[] = [];
    const missingCheckOutDays: string[] = [];

    for (const day of daysToCheck) {
      const list = byUserDay.get(`${person.id}::${day.key}`) ?? [];
      if (list.length === 0) {
        missingAllDays.push(day.label);
      } else if (list.length === 1) {
        const cap = list[0].caption.trim().toLowerCase();
        if (cap.includes('ra về')) {
          missingCheckInDays.push(day.label);
        } else {
          missingCheckOutDays.push(day.label);
        }
      } else {
        completeDays += 1;
      }
    }

    return {
      person,
      totalDays: daysToCheck.length,
      completeDays,
      missingAllDays,
      missingCheckInDays,
      missingCheckOutDays,
    };
  });
}
