import * as DayText from './dayText.ts';
import { type SkyFrame, skyGreeting } from './sky.ts';
import { minutesFromStart, workedMinutes } from './streakRules.ts';
import { dayKeyForDate, weekdayOf, type AttendanceData } from './types.ts';

export type TodayKind =
  | 'beforeStart'
  | 'late'
  | 'checkedIn'
  | 'checkedOut'
  | 'off'
  | 'notWorkDay'
  | 'firstDay';

export type TodayDisplayMode = 'clock' | 'arrival' | 'worked';

export type TodayAction = 'markOff' | 'cancelOff' | 'markOvertime' | 'cancelOvertime';

export function todayActionTitle(action: TodayAction): string {
  switch (action) {
    case 'markOff':
      return 'Hôm nay nghỉ';
    case 'cancelOff':
      return 'Huỷ ngày nghỉ';
    case 'markOvertime':
      return 'Hôm nay tăng ca';
    case 'cancelOvertime':
      return 'Huỷ tăng ca';
  }
}

export interface TodayState {
  kind: TodayKind;
  status: string;
  bigDisplay: string;
  displayMode: TodayDisplayMode;
  action: TodayAction | null;
  isNearWorkEnd: boolean;
  canHoldToCheckIn: boolean;
  canHoldToCheckOut: boolean;
  canHold: boolean;
}

export function arrivalText(minutes: number): string {
  if (minutes === 0) return 'đúng giờ';
  const amount = DayText.duration(minutes);
  return minutes < 0 ? `sớm ${amount}` : `muộn ${amount}`;
}

function checkedInStatus(minutes: number): string {
  if (minutes > 0) return 'Có mặt là được rồi';
  return `Có mặt ${arrivalText(minutes)}`;
}

export function buildTodayState(data: AttendanceData, now: Date): TodayState {
  const key = dayKeyForDate(now);
  const nowMinutes = now.getHours() * 60 + now.getMinutes();
  const workEndMinutes = data.workEndHour * 60 + data.workEndMinute;
  const isNearWorkEnd = nowMinutes >= workEndMinutes - 60;

  const checkIn = data.checkins[key];
  if (checkIn) {
    const worked = workedMinutes(checkIn);
    if (worked !== null) {
      return {
        kind: 'checkedOut',
        status: 'Trọn vẹn một ngày',
        bigDisplay: DayText.clock(Math.floor(worked / 60), worked % 60),
        displayMode: 'worked',
        action: null,
        isNearWorkEnd,
        canHoldToCheckIn: false,
        canHoldToCheckOut: false,
        canHold: false,
      };
    }

    const inDate = new Date(checkIn.time);
    const mins = minutesFromStart(inDate, data);
    return {
      kind: 'checkedIn',
      status: checkedInStatus(mins),
      bigDisplay: DayText.clockFromDate(inDate),
      displayMode: 'arrival',
      action: null,
      isNearWorkEnd,
      canHoldToCheckIn: false,
      canHoldToCheckOut: true,
      canHold: true,
    };
  }

  const currentClock = DayText.clockFromDate(now);

  if (data.offDays.includes(key)) {
    return {
      kind: 'off',
      status: 'Nghỉ ngơi đi, streak vẫn giữ',
      bigDisplay: currentClock,
      displayMode: 'clock',
      action: 'cancelOff',
      isNearWorkEnd,
      canHoldToCheckIn: false,
      canHoldToCheckOut: false,
      canHold: false,
    };
  }

  const isWorkDay = data.workDays.includes(weekdayOf(now));
  const isOvertime = data.overtimeDays.includes(key);
  if (!isWorkDay && !isOvertime) {
    return {
      kind: 'notWorkDay',
      status: 'Hôm nay được nghỉ',
      bigDisplay: currentClock,
      displayMode: 'clock',
      action: 'markOvertime',
      isNearWorkEnd,
      canHoldToCheckIn: true,
      canHoldToCheckOut: false,
      canHold: true,
    };
  }

  const action: TodayAction = isOvertime && !isWorkDay ? 'cancelOvertime' : 'markOff';

  if (Object.keys(data.checkins).length === 0) {
    const firstDayAction: TodayAction | null = isOvertime && !isWorkDay ? 'cancelOvertime' : null;
    return {
      kind: 'firstDay',
      status: 'Ngày đầu tiên. Giữ thẻ để bắt đầu',
      bigDisplay: currentClock,
      displayMode: 'clock',
      action: firstDayAction,
      isNearWorkEnd,
      canHoldToCheckIn: true,
      canHoldToCheckOut: false,
      canHold: true,
    };
  }

  const mins = minutesFromStart(now, data);
  if (mins < 0) {
    return {
      kind: 'beforeStart',
      status: `Còn ${DayText.duration(mins)} tới giờ làm`,
      bigDisplay: currentClock,
      displayMode: 'clock',
      action,
      isNearWorkEnd,
      canHoldToCheckIn: true,
      canHoldToCheckOut: false,
      canHold: true,
    };
  }
  if (mins === 0) {
    return {
      kind: 'beforeStart',
      status: 'Tới giờ làm rồi',
      bigDisplay: currentClock,
      displayMode: 'clock',
      action,
      isNearWorkEnd,
      canHoldToCheckIn: true,
      canHoldToCheckOut: false,
      canHold: true,
    };
  }

  const status =
    mins <= 60
      ? `Muộn ${DayText.duration(mins)}, vẫn kịp mà`
      : 'Chưa có mặt hôm nay, giữ thẻ là xong';
  return {
    kind: 'late',
    status,
    bigDisplay: currentClock,
    displayMode: 'clock',
    action,
    isNearWorkEnd,
    canHoldToCheckIn: true,
    canHoldToCheckOut: false,
    canHold: true,
  };
}

export function todayPraise(state: TodayState, minsFromStart: number | null): string | null {
  if (state.kind === 'checkedIn') {
    if (minsFromStart === null) return 'Có mặt là được rồi';
    if (minsFromStart < 0) return `Sớm ${DayText.duration(minsFromStart)}, đỉnh quá!`;
    if (minsFromStart === 0) return 'Đúng giờ chuẩn chỉnh!';
    return 'Có mặt là được rồi';
  }
  if (state.kind === 'checkedOut') {
    return 'Trọn vẹn một ngày, nghỉ ngơi nhé!';
  }
  return null;
}

export function todayFooterLine(
  state: TodayState,
  minsFromStart: number | null,
  sky: SkyFrame,
  best: number
): string {
  const lead = todayPraise(state, minsFromStart) ?? skyGreeting(sky);
  if (best <= 0) return lead;
  return `${lead} · Kỷ lục ${best} ngày`;
}
