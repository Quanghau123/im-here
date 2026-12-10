export type DayKey = string;

export type PhotoKind = 'checkIn' | 'checkOut';

export interface CheckOut {
  time: string;
  photoFile?: string | null;
  videoFile?: string | null;
}

export interface CheckIn {
  time: string;
  photoFile: string;
  videoFile?: string | null;
  checkOut?: CheckOut | null;
}

export interface AttendanceData {
  checkins: Record<DayKey, CheckIn>;
  /** 1 = CN, 2 = T2 ... 7 = T7 (matches Swift Calendar.weekday). */
  workDays: number[];
  offDays: DayKey[];
  overtimeDays: DayKey[];
  workStartHour: number;
  workStartMinute: number;
  remindersOn: boolean;
  workEndHour: number;
  workEndMinute: number;
  checkoutRemindersOn: boolean;
  photoRetentionDays: number | null;
  compactPhotos: boolean;
}

export function defaultAttendanceData(): AttendanceData {
  return {
    checkins: {},
    workDays: [2, 3, 4, 5, 6],
    offDays: [],
    overtimeDays: [],
    workStartHour: 9,
    workStartMinute: 0,
    remindersOn: true,
    workEndHour: 18,
    workEndMinute: 0,
    checkoutRemindersOn: false,
    photoRetentionDays: null,
    compactPhotos: false,
  };
}

function normalizeTime(value: unknown): string | null {
  if (typeof value === 'string') {
    const parsed = new Date(value);
    return Number.isNaN(parsed.getTime()) ? null : parsed.toISOString();
  }
  if (typeof value === 'number' && Number.isFinite(value)) {
    const parsed = new Date(value);
    return Number.isNaN(parsed.getTime()) ? null : parsed.toISOString();
  }
  return null;
}

function parseCheckOut(raw: unknown): CheckOut | null {
  if (!raw || typeof raw !== 'object') return null;
  const obj = raw as Record<string, unknown>;
  const time = normalizeTime(obj.time);
  if (!time) return null;
  return {
    time,
    photoFile: typeof obj.photoFile === 'string' && obj.photoFile.length > 0 ? obj.photoFile : null,
    videoFile: typeof obj.videoFile === 'string' && obj.videoFile.length > 0 ? obj.videoFile : null,
  };
}

function parseCheckIn(raw: unknown): CheckIn | null {
  if (!raw || typeof raw !== 'object') return null;
  const obj = raw as Record<string, unknown>;
  const time = normalizeTime(obj.time);
  if (!time || typeof obj.photoFile !== 'string') return null;
  return {
    time,
    photoFile: obj.photoFile,
    videoFile: typeof obj.videoFile === 'string' && obj.videoFile.length > 0 ? obj.videoFile : null,
    checkOut: parseCheckOut(obj.checkOut),
  };
}

export function parseAttendanceData(raw: unknown): AttendanceData {
  const defaults = defaultAttendanceData();
  if (!raw || typeof raw !== 'object') return defaults;
  const obj = raw as Record<string, unknown>;

  const checkins: Record<DayKey, CheckIn> = {};
  if (obj.checkins && typeof obj.checkins === 'object' && !Array.isArray(obj.checkins)) {
    for (const [key, value] of Object.entries(obj.checkins as Record<string, unknown>)) {
      const parsed = parseCheckIn(value);
      if (parsed && dateForDayKey(key) !== null) {
        checkins[key] = parsed;
      }
    }
  }

  const workDays = Array.isArray(obj.workDays)
    ? Array.from(new Set(obj.workDays.filter((d): d is number => typeof d === 'number' && d >= 1 && d <= 7)))
    : defaults.workDays;

  const offDays = Array.isArray(obj.offDays)
    ? Array.from(new Set(obj.offDays.filter((d): d is string => typeof d === 'string')))
    : defaults.offDays;

  const overtimeDays = Array.isArray(obj.overtimeDays)
    ? Array.from(new Set(obj.overtimeDays.filter((d): d is string => typeof d === 'string')))
    : defaults.overtimeDays;

  const clamp = (val: unknown, min: number, max: number, fallback: number): number => {
    if (typeof val !== 'number' || !Number.isFinite(val)) return fallback;
    return Math.min(max, Math.max(min, Math.trunc(val)));
  };

  return {
    checkins,
    workDays: workDays.length > 0 ? workDays : defaults.workDays,
    offDays,
    overtimeDays,
    workStartHour: clamp(obj.workStartHour, 0, 23, defaults.workStartHour),
    workStartMinute: clamp(obj.workStartMinute, 0, 59, defaults.workStartMinute),
    remindersOn: typeof obj.remindersOn === 'boolean' ? obj.remindersOn : defaults.remindersOn,
    workEndHour: clamp(obj.workEndHour, 0, 23, defaults.workEndHour),
    workEndMinute: clamp(obj.workEndMinute, 0, 59, defaults.workEndMinute),
    checkoutRemindersOn:
      typeof obj.checkoutRemindersOn === 'boolean' ? obj.checkoutRemindersOn : defaults.checkoutRemindersOn,
    photoRetentionDays:
      typeof obj.photoRetentionDays === 'number' && Number.isFinite(obj.photoRetentionDays) && obj.photoRetentionDays > 0
        ? Math.trunc(obj.photoRetentionDays)
        : null,
    compactPhotos: typeof obj.compactPhotos === 'boolean' ? obj.compactPhotos : defaults.compactPhotos,
  };
}

export function dayKeyForDate(date: Date): DayKey {
  const y = String(date.getFullYear()).padStart(4, '0');
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function dateForDayKey(key: DayKey): Date | null {
  const pieces = key.split('-');
  if (pieces.length !== 3) return null;
  const year = Number(pieces[0]);
  const month = Number(pieces[1]);
  const day = Number(pieces[2]);
  if (!Number.isInteger(year) || !Number.isInteger(month) || !Number.isInteger(day)) return null;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  const date = new Date(year, month - 1, day, 0, 0, 0, 0);
  return dayKeyForDate(date) === key ? date : null;
}

export function startOfDay(date: Date): Date {
  return new Date(date.getFullYear(), date.getMonth(), date.getDate(), 0, 0, 0, 0);
}

export function addDays(date: Date, days: number): Date {
  return new Date(date.getFullYear(), date.getMonth(), date.getDate() + days, date.getHours(), date.getMinutes(), date.getSeconds(), date.getMilliseconds());
}

/** 1 = CN, 2 = T2 ... 7 = T7 */
export function weekdayOf(date: Date): number {
  return date.getDay() + 1;
}
