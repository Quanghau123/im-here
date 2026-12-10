import { weekdayOf } from './types.ts';

export function clock(hour: number, minute: number): string {
  const m = minute < 10 ? `0${minute}` : `${minute}`;
  return `${hour}:${m}`;
}

export function clockFromDate(date: Date): string {
  return clock(date.getHours(), date.getMinutes());
}

export function weekdayName(weekday: number): string {
  switch (weekday) {
    case 1:
      return 'Chủ Nhật';
    case 2:
      return 'Thứ Hai';
    case 3:
      return 'Thứ Ba';
    case 4:
      return 'Thứ Tư';
    case 5:
      return 'Thứ Năm';
    case 6:
      return 'Thứ Sáu';
    default:
      return 'Thứ Bảy';
  }
}

export function longDate(date: Date): string {
  const wd = weekdayName(weekdayOf(date));
  return `${wd}, ${date.getDate()} tháng ${date.getMonth() + 1}`;
}

export function shortDate(date: Date): string {
  const wd = weekdayName(weekdayOf(date));
  return `${wd} ${date.getDate()}/${date.getMonth() + 1}`;
}

export function duration(minutes: number): string {
  const total = Math.abs(Math.trunc(minutes));
  const hours = Math.floor(total / 60);
  const rest = total % 60;
  if (hours === 0) return `${rest} phút`;
  return rest === 0 ? `${hours} giờ` : `${hours} giờ ${rest} phút`;
}

export function shortDuration(minutes: number): string {
  const total = Math.abs(Math.trunc(minutes));
  const hours = Math.floor(total / 60);
  const rest = total % 60;
  if (hours === 0) return `${rest}p`;
  return rest === 0 ? `${hours}g` : `${hours}g ${rest}p`;
}

export function monthTitle(year: number, month: number, currentYear: number): string {
  return year === currentYear ? `Tháng ${month}` : `Tháng ${month}, ${year}`;
}
