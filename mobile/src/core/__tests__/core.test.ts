import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { defaultAttendanceData, parseAttendanceData, dayKeyForDate, dateForDayKey } from '../types.ts';
import { streak, bestStreak, isDue, minutesFromStart, monthAttendance, weekWorkedMinutes } from '../streakRules.ts';
import { planReminders } from '../reminders.ts';
import { buildTodayState } from '../todayState.ts';
import { buildFilmStripItems } from '../filmStripPlan.ts';
import { buildHistoryMonths, buildHistorySummary } from '../historyPlan.ts';
import { skyForHour, skyGradientColors } from '../sky.ts';

function d(year: number, month: number, day: number, hour = 9, minute = 0): Date {
  return new Date(year, month - 1, day, hour, minute, 0, 0);
}

describe('AttendanceData & Calendar helpers', () => {
  it('formats and parses dayKeys strictly', () => {
    const dt = d(2026, 12, 9, 8, 30);
    assert.equal(dayKeyForDate(dt), '2026-12-09');
    assert.equal(dateForDayKey('2026-12-09')?.getDate(), 9);
    assert.equal(dateForDayKey('2026-13-01'), null);
    assert.equal(dateForDayKey('invalid'), null);
  });

  it('recovers gracefully from partial or corrupt attendance JSON', () => {
    const parsed = parseAttendanceData({ workStartHour: 8, checkins: { bad: { time: 'x' } } });
    assert.equal(parsed.workStartHour, 8);
    assert.equal(parsed.workStartMinute, 0);
    assert.deepEqual(parsed.workDays, [2, 3, 4, 5, 6]);
    assert.deepEqual(parsed.checkins, {});
  });
});

describe('StreakRules', () => {
  it('counts streak across weekends and offDays without breaking today if not checked in yet', () => {
    const data = defaultAttendanceData();
    // 2026-12-04 (Fri), 2026-12-07 (Mon), 2026-12-08 (Tue off), 2026-12-09 (Wed today, not checked in)
    data.checkins['2026-12-04'] = { time: d(2026, 12, 4, 8, 50).toISOString(), photoFile: '2026-12-04.jpg' };
    data.checkins['2026-12-07'] = { time: d(2026, 12, 7, 9, 5).toISOString(), photoFile: '2026-12-07.jpg' };
    data.offDays = ['2026-12-08'];

    const today = d(2026, 12, 9, 8, 40);
    assert.equal(streak(data, today), 2);
    assert.equal(bestStreak(data, today), 2);

    // If marked overtime on Sunday 2026-12-06 and missed, streak stops at Mon 2026-12-07
    data.overtimeDays = ['2026-12-06'];
    assert.equal(isDue(data, d(2026, 12, 6)), true);
    assert.equal(streak(data, today), 1);
    assert.equal(bestStreak(data, today), 1);
  });

  it('computes minutesFromStart, weekWorkedMinutes, and monthAttendance', () => {
    const data = defaultAttendanceData();
    data.checkins['2026-12-07'] = {
      time: d(2026, 12, 7, 8, 30).toISOString(),
      photoFile: '2026-12-07.jpg',
      checkOut: { time: d(2026, 12, 7, 17, 30).toISOString() },
    };
    data.checkins['2026-12-08'] = {
      time: d(2026, 12, 8, 9, 10).toISOString(),
      photoFile: '2026-12-08.jpg',
    };

    assert.equal(minutesFromStart(d(2026, 12, 7, 8, 30), data), -30);
    assert.equal(weekWorkedMinutes(data, d(2026, 12, 8), d(2026, 12, 8, 11, 10)), 540 + 120);
    assert.deepEqual(monthAttendance(data, d(2026, 12, 8), d(2026, 12, 8)), { present: 2, required: 2 });
  });
});

describe('TodayState, FilmStrip, History & Reminders', () => {
  it('builds TodayState across beforeStart, late, checkedIn, checkedOut, off', () => {
    const data = defaultAttendanceData();
    data.checkins['2026-12-08'] = { time: d(2026, 12, 8, 9, 0).toISOString(), photoFile: '2026-12-08.jpg' };

    const before = buildTodayState(data, d(2026, 12, 9, 8, 38));
    assert.equal(before.kind, 'beforeStart');
    assert.equal(before.status, 'Còn 22 phút tới giờ làm');

    const late = buildTodayState(data, d(2026, 12, 9, 9, 12));
    assert.equal(late.kind, 'late');
    assert.equal(late.status, 'Muộn 12 phút, vẫn kịp mà');

    data.checkins['2026-12-09'] = { time: d(2026, 12, 9, 8, 12).toISOString(), photoFile: '2026-12-09.jpg' };
    const checkedIn = buildTodayState(data, d(2026, 12, 9, 10, 0));
    assert.equal(checkedIn.kind, 'checkedIn');
    assert.equal(checkedIn.bigDisplay, '8:12');

    data.checkins['2026-12-09'].checkOut = { time: d(2026, 12, 9, 17, 45).toISOString() };
    const checkedOut = buildTodayState(data, d(2026, 12, 9, 18, 0));
    assert.equal(checkedOut.kind, 'checkedOut');
    assert.equal(checkedOut.bigDisplay, '9:33');
  });

  it('plans film strip, history months, and reminders', () => {
    const data = defaultAttendanceData();
    data.checkoutRemindersOn = true;
    data.checkins['2026-12-08'] = { time: d(2026, 12, 8, 8, 50).toISOString(), photoFile: '2026-12-08.jpg' };

    const strip = buildFilmStripItems(data, d(2026, 12, 9, 8, 0));
    assert.equal(strip[0].type, 'photo');
    assert.equal(strip[1].type, 'today');
    assert.equal(strip[2].type, 'next');

    const summary = buildHistorySummary(data, d(2026, 12, 9, 8, 0));
    assert.equal(summary.presentDays, 1);
    const months = buildHistoryMonths(data, d(2026, 12, 9, 8, 0));
    assert.equal(months.length, 1);
    assert.equal(months[0].days.length, 13); // Wed Dec 9 -> end of week Sun Dec 13

    const reminders = planReminders(data, d(2026, 12, 9, 8, 0), 3);
    assert.equal(reminders.length, 3);
    assert.match(reminders[0].body, /Streak 1 ngày/);
  });

  it('selects sky frame by hour and blends near boundaries', () => {
    assert.equal(skyForHour(7), 'dawn');
    assert.equal(skyForHour(13), 'day');
    assert.equal(skyForHour(17), 'dusk');
    assert.equal(skyForHour(22), 'night');
    assert.equal(skyGradientColors('auto', d(2026, 12, 9, 13, 0))[0], '#7DB8F2');
  });
});
