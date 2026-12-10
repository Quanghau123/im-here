import AsyncStorage from '@react-native-async-storage/async-storage';
import { Directory, File, Paths } from 'expo-file-system';
import { manipulateAsync, SaveFormat } from 'expo-image-manipulator';
import * as VideoThumbnails from 'expo-video-thumbnails';
import React, { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import type { SkyMode } from '../core/sky.ts';
import { bestStreak, isDue, streak } from '../core/streakRules.ts';
import {
  dateForDayKey,
  dayKeyForDate,
  defaultAttendanceData,
  parseAttendanceData,
  startOfDay,
  type AttendanceData,
  type CheckIn,
  type DayKey,
  type PhotoKind,
} from '../core/types.ts';
import { requestNotificationPermissions, rescheduleReminders } from './reminderService.ts';

export type CompanionKind = 'off' | 'dom' | 'cloud';

const SKY_MODE_KEY = 'skyMode';
const COMPANION_KEY = 'companion';

const DATA_FILE = new File(Paths.document, 'attendance.json');
const CHECKINS_DIR = new Directory(Paths.document, 'checkins');

function ensureCheckinsDir(): void {
  if (!CHECKINS_DIR.exists) {
    CHECKINS_DIR.create({ intermediates: true, idempotent: true });
  }
}

function fileForName(fileName: string): File {
  return new File(CHECKINS_DIR, fileName);
}

async function compressAndSavePhoto(
  sourceUri: string,
  width: number | undefined,
  height: number | undefined,
  destName: string,
  compact: boolean
): Promise<string> {
  ensureCheckinsDir();
  const maxSide = compact ? 800 : 1600;
  const quality = compact ? 0.6 : 0.8;

  const actions: { resize: { width?: number; height?: number } }[] = [];
  if (width && height) {
    const longest = Math.max(width, height);
    if (longest > maxSide) {
      if (width >= height) {
        actions.push({ resize: { width: maxSide } });
      } else {
        actions.push({ resize: { height: maxSide } });
      }
    }
  } else {
    actions.push({ resize: { width: maxSide } });
  }

  const manipulated = await manipulateAsync(sourceUri, actions, {
    compress: quality,
    format: SaveFormat.JPEG,
  });

  const destFile = fileForName(destName);
  if (destFile.exists) {
    destFile.delete();
  }
  const srcFile = new File(manipulated.uri);
  srcFile.copy(destFile);
  return destName;
}

async function saveVideoAndThumbnail(
  sourceUri: string,
  photoName: string,
  videoName: string,
  compact: boolean
): Promise<{ photoFile: string; videoFile: string }> {
  ensureCheckinsDir();
  const thumb = await VideoThumbnails.getThumbnailAsync(sourceUri, { time: 500 });
  await compressAndSavePhoto(thumb.uri, thumb.width, thumb.height, photoName, compact);

  const videoDest = fileForName(videoName);
  if (videoDest.exists) {
    videoDest.delete();
  }
  const srcVideo = new File(sourceUri);
  srcVideo.copy(videoDest);
  return { photoFile: photoName, videoFile: videoName };
}

interface AttendanceContextValue {
  loaded: boolean;
  data: AttendanceData;
  skyMode: SkyMode;
  companion: CompanionKind;
  setSkyMode: (mode: SkyMode) => void;
  setCompanion: (kind: CompanionKind) => void;
  photoUri: (fileName: string | null | undefined) => string | null;
  videoUri: (key: DayKey, kind: PhotoKind) => string | null;
  hasVideo: (key: DayKey) => boolean;
  currentStreak: (today?: Date) => number;
  maxStreak: (today?: Date) => number;
  checkInPhoto: (uri: string, width?: number, height?: number, at?: Date) => Promise<void>;
  checkInVideo: (uri: string, at?: Date) => Promise<void>;
  checkOutPhoto: (uri: string | null, width?: number, height?: number, at?: Date) => Promise<void>;
  checkOutVideo: (uri: string | null, at?: Date) => Promise<void>;
  setCheckOutTime: (time: Date, key: DayKey) => Promise<void>;
  toggleOff: (day: Date) => void;
  toggleOvertime: (day: Date) => void;
  setWorkDays: (days: number[]) => void;
  setWorkStart: (hour: number, minute: number) => void;
  setWorkEnd: (hour: number, minute: number) => void;
  setRemindersOn: (isOn: boolean) => void;
  setCheckoutRemindersOn: (isOn: boolean) => void;
  setPhotoRetentionDays: (days: number | null) => void;
  setCompactPhotos: (isOn: boolean) => void;
  daysWithExpiredPhotos: (retentionDays: number, today?: Date) => DayKey[];
  pruneExpiredPhotos: (today?: Date) => DayKey[];
  enableRemindersPermission: () => Promise<void>;
}

const AttendanceContext = createContext<AttendanceContextValue | null>(null);

export function AttendanceProvider({ children }: { children: React.ReactNode }) {
  const [loaded, setLoaded] = useState(false);
  const [data, setData] = useState<AttendanceData>(defaultAttendanceData);
  const [skyMode, setSkyModeState] = useState<SkyMode>('auto');
  const [companion, setCompanionState] = useState<CompanionKind>('dom');

  useEffect(() => {
    let active = true;
    (async () => {
      try {
        if (DATA_FILE.exists) {
          const text = await DATA_FILE.text();
          const parsed = parseAttendanceData(JSON.parse(text));
          if (active) setData(parsed);
        }
      } catch {
        // Keep defaults if file is missing or unreadable.
      }
      try {
        const [savedSky, savedComp] = await Promise.all([
          AsyncStorage.getItem(SKY_MODE_KEY),
          AsyncStorage.getItem(COMPANION_KEY),
        ]);
        if (active && savedSky && ['auto', 'dawn', 'day', 'dusk', 'night'].includes(savedSky)) {
          setSkyModeState(savedSky as SkyMode);
        }
        if (active && savedComp && ['off', 'dom', 'cloud'].includes(savedComp)) {
          setCompanionState(savedComp as CompanionKind);
        }
      } catch {
        // Ignore AsyncStorage read errors.
      }
      if (active) setLoaded(true);
    })();
    return () => {
      active = false;
    };
  }, []);

  const persistData = useCallback((next: AttendanceData) => {
    setData(next);
    try {
      DATA_FILE.write(JSON.stringify(next, null, 2));
    } catch {
      // Ignore write error in restricted environments.
    }
    void rescheduleReminders(next);
  }, []);

  const updateData = useCallback(
    (updater: (prev: AttendanceData) => AttendanceData) => {
      setData((prev) => {
        const next = updater(prev);
        try {
          DATA_FILE.write(JSON.stringify(next, null, 2));
        } catch {
          // Ignore write error.
        }
        void rescheduleReminders(next);
        return next;
      });
    },
    []
  );

  const setSkyMode = useCallback((mode: SkyMode) => {
    setSkyModeState(mode);
    void AsyncStorage.setItem(SKY_MODE_KEY, mode);
  }, []);

  const setCompanion = useCallback((kind: CompanionKind) => {
    setCompanionState(kind);
    void AsyncStorage.setItem(COMPANION_KEY, kind);
  }, []);

  const photoUri = useCallback((fileName: string | null | undefined): string | null => {
    if (!fileName) return null;
    const f = fileForName(fileName);
    return f.exists ? f.uri : null;
  }, []);

  const videoUri = useCallback(
    (key: DayKey, kind: PhotoKind): string | null => {
      const checkIn = data.checkins[key];
      const fileName = kind === 'checkIn' ? checkIn?.videoFile : checkIn?.checkOut?.videoFile;
      if (!fileName) return null;
      const f = fileForName(fileName);
      return f.exists ? f.uri : null;
    },
    [data.checkins]
  );

  const hasVideo = useCallback(
    (key: DayKey): boolean => videoUri(key, 'checkIn') !== null || videoUri(key, 'checkOut') !== null,
    [videoUri]
  );

  const checkInPhoto = useCallback(
    async (uri: string, width?: number, height?: number, at: Date = new Date()) => {
      const key = dayKeyForDate(at);
      const photoFile = `${key}.jpg`;
      await compressAndSavePhoto(uri, width, height, photoFile, data.compactPhotos);

      const prevVideo = data.checkins[key]?.videoFile ?? `${key}.mp4`;
      const videoFileRef = fileForName(prevVideo);
      if (videoFileRef.exists) videoFileRef.delete();

      updateData((prev) => {
        const existing = prev.checkins[key];
        const nextCheckIn: CheckIn = {
          time: existing?.time ?? at.toISOString(),
          photoFile,
          videoFile: null,
          checkOut: existing?.checkOut ?? null,
        };
        return {
          ...prev,
          checkins: { ...prev.checkins, [key]: nextCheckIn },
        };
      });
    },
    [data.checkins, data.compactPhotos, updateData]
  );

  const checkInVideo = useCallback(
    async (uri: string, at: Date = new Date()) => {
      const key = dayKeyForDate(at);
      const saved = await saveVideoAndThumbnail(uri, `${key}.jpg`, `${key}.mp4`, data.compactPhotos);
      updateData((prev) => {
        const existing = prev.checkins[key];
        const nextCheckIn: CheckIn = {
          time: existing?.time ?? at.toISOString(),
          photoFile: saved.photoFile,
          videoFile: saved.videoFile,
          checkOut: existing?.checkOut ?? null,
        };
        return {
          ...prev,
          checkins: { ...prev.checkins, [key]: nextCheckIn },
        };
      });
    },
    [data.compactPhotos, updateData]
  );

  const checkOutPhoto = useCallback(
    async (uri: string | null, width?: number, height?: number, at: Date = new Date()) => {
      const key = dayKeyForDate(at);
      const existing = data.checkins[key];
      if (!existing) throw new Error('Chưa có mặt hôm nay.');
      if (at.getTime() <= new Date(existing.time).getTime()) {
        throw new Error('Giờ ra về phải sau giờ vào.');
      }

      let photoFile: string | null = null;
      if (uri) {
        photoFile = `${key}-out.jpg`;
        await compressAndSavePhoto(uri, width, height, photoFile, data.compactPhotos);
      }

      const prevVideo = existing.checkOut?.videoFile ?? `${key}-out.mp4`;
      const videoFileRef = fileForName(prevVideo);
      if (videoFileRef.exists) videoFileRef.delete();

      updateData((prev) => {
        const cur = prev.checkins[key];
        if (!cur) return prev;
        return {
          ...prev,
          checkins: {
            ...prev.checkins,
            [key]: {
              ...cur,
              checkOut: { time: at.toISOString(), photoFile, videoFile: null },
            },
          },
        };
      });
    },
    [data.checkins, data.compactPhotos, updateData]
  );

  const checkOutVideo = useCallback(
    async (uri: string | null, at: Date = new Date()) => {
      if (!uri) {
        await checkOutPhoto(null, undefined, undefined, at);
        return;
      }
      const key = dayKeyForDate(at);
      const existing = data.checkins[key];
      if (!existing) throw new Error('Chưa có mặt hôm nay.');
      if (at.getTime() <= new Date(existing.time).getTime()) {
        throw new Error('Giờ ra về phải sau giờ vào.');
      }

      const saved = await saveVideoAndThumbnail(uri, `${key}-out.jpg`, `${key}-out.mp4`, data.compactPhotos);
      updateData((prev) => {
        const cur = prev.checkins[key];
        if (!cur) return prev;
        return {
          ...prev,
          checkins: {
            ...prev.checkins,
            [key]: {
              ...cur,
              checkOut: { time: at.toISOString(), photoFile: saved.photoFile, videoFile: saved.videoFile },
            },
          },
        };
      });
    },
    [checkOutPhoto, data.checkins, data.compactPhotos, updateData]
  );

  const setCheckOutTime = useCallback(
    async (time: Date, key: DayKey) => {
      const existing = data.checkins[key];
      if (!existing) throw new Error('Ngày này chưa có mặt.');
      if (time.getTime() <= new Date(existing.time).getTime()) {
        throw new Error('Giờ ra về phải sau giờ vào.');
      }
      updateData((prev) => {
        const cur = prev.checkins[key];
        if (!cur) return prev;
        return {
          ...prev,
          checkins: {
            ...prev.checkins,
            [key]: {
              ...cur,
              checkOut: {
                time: time.toISOString(),
                photoFile: cur.checkOut?.photoFile ?? null,
                videoFile: cur.checkOut?.videoFile ?? null,
              },
            },
          },
        };
      });
    },
    [data.checkins, updateData]
  );

  const toggleOff = useCallback(
    (day: Date) => {
      const key = dayKeyForDate(day);
      updateData((prev) => {
        const isAlreadyOff = prev.offDays.includes(key);
        return {
          ...prev,
          offDays: isAlreadyOff ? prev.offDays.filter((k) => k !== key) : [...prev.offDays, key],
          overtimeDays: isAlreadyOff ? prev.overtimeDays : prev.overtimeDays.filter((k) => k !== key),
        };
      });
    },
    [updateData]
  );

  const toggleOvertime = useCallback(
    (day: Date) => {
      const key = dayKeyForDate(day);
      updateData((prev) => {
        const isAlreadyOt = prev.overtimeDays.includes(key);
        return {
          ...prev,
          overtimeDays: isAlreadyOt
            ? prev.overtimeDays.filter((k) => k !== key)
            : [...prev.overtimeDays, key],
          offDays: isAlreadyOt ? prev.offDays : prev.offDays.filter((k) => k !== key),
        };
      });
    },
    [updateData]
  );

  const setWorkDays = useCallback(
    (days: number[]) => {
      if (days.length === 0) return;
      updateData((prev) => ({ ...prev, workDays: Array.from(new Set(days)).sort() }));
    },
    [updateData]
  );

  const setWorkStart = useCallback(
    (hour: number, minute: number) => {
      updateData((prev) => ({
        ...prev,
        workStartHour: Math.min(23, Math.max(0, hour)),
        workStartMinute: Math.min(59, Math.max(0, minute)),
      }));
    },
    [updateData]
  );

  const setWorkEnd = useCallback(
    (hour: number, minute: number) => {
      updateData((prev) => ({
        ...prev,
        workEndHour: Math.min(23, Math.max(0, hour)),
        workEndMinute: Math.min(59, Math.max(0, minute)),
      }));
    },
    [updateData]
  );

  const setRemindersOn = useCallback(
    (isOn: boolean) => updateData((prev) => ({ ...prev, remindersOn: isOn })),
    [updateData]
  );

  const setCheckoutRemindersOn = useCallback(
    (isOn: boolean) => updateData((prev) => ({ ...prev, checkoutRemindersOn: isOn })),
    [updateData]
  );

  const setPhotoRetentionDays = useCallback(
    (days: number | null) => updateData((prev) => ({ ...prev, photoRetentionDays: days })),
    [updateData]
  );

  const setCompactPhotos = useCallback(
    (isOn: boolean) => updateData((prev) => ({ ...prev, compactPhotos: isOn })),
    [updateData]
  );

  const daysWithExpiredPhotos = useCallback(
    (retentionDays: number, today: Date = new Date()): DayKey[] => {
      const todayStart = startOfDay(today);
      const cutoff = new Date(
        todayStart.getFullYear(),
        todayStart.getMonth(),
        todayStart.getDate() - retentionDays
      );
      return Object.keys(data.checkins)
        .filter((key) => {
          const day = dateForDayKey(key);
          if (!day || day.getTime() >= cutoff.getTime()) return false;
          const names = [
            `${key}.jpg`,
            `${key}-out.jpg`,
            `${key}.mp4`,
            `${key}-out.mp4`,
          ];
          return names.some((n) => fileForName(n).exists);
        })
        .sort();
    },
    [data.checkins]
  );

  const pruneExpiredPhotos = useCallback(
    (today: Date = new Date()): DayKey[] => {
      if (data.photoRetentionDays === null) return [];
      const expired = daysWithExpiredPhotos(data.photoRetentionDays, today);
      if (expired.length === 0) return [];

      const nextCheckins = { ...data.checkins };
      let changed = false;

      for (const key of expired) {
        for (const name of [`${key}.jpg`, `${key}-out.jpg`, `${key}.mp4`, `${key}-out.mp4`]) {
          const f = fileForName(name);
          if (f.exists) {
            try {
              f.delete();
            } catch {
              // Ignore delete error.
            }
          }
        }
        const entry = nextCheckins[key];
        if (entry) {
          if (entry.videoFile || entry.checkOut?.videoFile) {
            changed = true;
            nextCheckins[key] = {
              ...entry,
              videoFile: null,
              checkOut: entry.checkOut ? { ...entry.checkOut, videoFile: null } : null,
            };
          }
        }
      }

      if (changed) {
        persistData({ ...data, checkins: nextCheckins });
      }
      return expired;
    },
    [data, daysWithExpiredPhotos, persistData]
  );

  const enableRemindersPermission = useCallback(async () => {
    await requestNotificationPermissions();
    await rescheduleReminders(data);
  }, [data]);

  const value = useMemo<AttendanceContextValue>(
    () => ({
      loaded,
      data,
      skyMode,
      companion,
      setSkyMode,
      setCompanion,
      photoUri,
      videoUri,
      hasVideo,
      currentStreak: (today = new Date()) => streak(data, today),
      maxStreak: (today = new Date()) => bestStreak(data, today),
      checkInPhoto,
      checkInVideo,
      checkOutPhoto,
      checkOutVideo,
      setCheckOutTime,
      toggleOff,
      toggleOvertime,
      setWorkDays,
      setWorkStart,
      setWorkEnd,
      setRemindersOn,
      setCheckoutRemindersOn,
      setPhotoRetentionDays,
      setCompactPhotos,
      daysWithExpiredPhotos,
      pruneExpiredPhotos,
      enableRemindersPermission,
    }),
    [
      loaded,
      data,
      skyMode,
      companion,
      setSkyMode,
      setCompanion,
      photoUri,
      videoUri,
      hasVideo,
      checkInPhoto,
      checkInVideo,
      checkOutPhoto,
      checkOutVideo,
      setCheckOutTime,
      toggleOff,
      toggleOvertime,
      setWorkDays,
      setWorkStart,
      setWorkEnd,
      setRemindersOn,
      setCheckoutRemindersOn,
      setPhotoRetentionDays,
      setCompactPhotos,
      daysWithExpiredPhotos,
      pruneExpiredPhotos,
      enableRemindersPermission,
    ]
  );

  return <AttendanceContext.Provider value={value}>{children}</AttendanceContext.Provider>;
}

export function useAttendance(): AttendanceContextValue {
  const ctx = useContext(AttendanceContext);
  if (!ctx) throw new Error('useAttendance must be used inside AttendanceProvider');
  return ctx;
}

export { isDue };
