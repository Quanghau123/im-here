import { Ionicons } from '@expo/vector-icons';
import DateTimePicker from '@react-native-community/datetimepicker';
import * as Haptics from 'expo-haptics';
import { LinearGradient } from 'expo-linear-gradient';
import React, { useState } from 'react';
import { Alert, Platform, Pressable, ScrollView, StyleSheet, Switch, Text, View } from 'react-native';
import { CompanionView } from '../components/CompanionView.tsx';
import * as DayText from '../core/dayText.ts';
import {
  SKY_MODE_OPTIONS,
  currentSky,
  settingsStatusText,
  skyGradientColors,
  skyTokens,
  type SkyMode,
} from '../core/sky.ts';
import { type CompanionKind, useAttendance } from '../services/attendanceStore.tsx';

const WEEKDAYS: { short: string; weekday: number }[] = [
  { short: 'T2', weekday: 2 },
  { short: 'T3', weekday: 3 },
  { short: 'T4', weekday: 4 },
  { short: 'T5', weekday: 5 },
  { short: 'T6', weekday: 6 },
  { short: 'T7', weekday: 7 },
  { short: 'CN', weekday: 1 },
];

const COMPANION_OPTIONS: { value: CompanionKind; title: string }[] = [
  { value: 'off', title: 'Không có' },
  { value: 'dom', title: 'Đốm' },
  { value: 'cloud', title: 'Mây' },
];

const RETENTION_OPTIONS: { value: number | null; title: string }[] = [
  { value: null, title: 'Không bao giờ' },
  { value: 30, title: '30 ngày' },
  { value: 60, title: '60 ngày' },
  { value: 90, title: '90 ngày' },
  { value: 180, title: '180 ngày' },
  { value: 365, title: '1 năm' },
];

export function SettingsScreen({ now }: { now: Date }) {
  const {
    data,
    skyMode,
    companion,
    setSkyMode,
    setCompanion,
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
  } = useAttendance();

  const sky = currentSky(skyMode, now);
  const tokens = skyTokens(sky);
  const statusText = settingsStatusText(sky, skyMode);

  const [pickingTarget, setPickingTarget] = useState<'start' | 'end' | null>(null);

  const toggleWeekday = (wd: number) => {
    void Haptics.selectionAsync();
    if (data.workDays.includes(wd)) {
      if (data.workDays.length <= 1) return;
      setWorkDays(data.workDays.filter((d) => d !== wd));
    } else {
      setWorkDays([...data.workDays, wd]);
    }
  };

  const handleRetentionSelect = (days: number | null) => {
    void Haptics.selectionAsync();
    if (days === null) {
      setPhotoRetentionDays(null);
      return;
    }
    const affected = daysWithExpiredPhotos(days, now).length;
    if (affected > 0) {
      Alert.alert(
        `Xoá ảnh của ${affected} ngày cũ hơn ${days} ngày?`,
        'Ảnh đã xoá không lấy lại được. Giờ vào, giờ ra và chuỗi ngày vẫn giữ nguyên.',
        [
          { text: 'Huỷ', style: 'cancel' },
          {
            text: `Xoá ảnh của ${affected} ngày`,
            style: 'destructive',
            onPress: () => {
              setPhotoRetentionDays(days);
              pruneExpiredPhotos(now);
            },
          },
        ]
      );
    } else {
      setPhotoRetentionDays(days);
    }
  };

  const timePickerDate = (() => {
    const d = new Date(now);
    if (pickingTarget === 'end') {
      d.setHours(data.workEndHour, data.workEndMinute, 0, 0);
    } else {
      d.setHours(data.workStartHour, data.workStartMinute, 0, 0);
    }
    return d;
  })();

  return (
    <ScrollView style={styles.root} contentContainerStyle={styles.content} showsVerticalScrollIndicator={false}>
      <View style={styles.headerRow}>
        <Text style={[styles.title, { color: tokens.ink }]}>Cài đặt</Text>
        <View style={[styles.statusPill, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}>
          <Ionicons
            name={sky === 'night' ? 'moon-outline' : sky === 'dawn' || sky === 'dusk' ? 'partly-sunny-outline' : 'sunny-outline'}
            size={15}
            color={tokens.accentText}
          />
          <Text style={[styles.statusPillText, { color: tokens.ink }]}>{statusText}</Text>
        </View>
      </View>

      {/* Sky Mode */}
      <Text style={[styles.sectionTitle, { color: tokens.inkSecondary }]}>BẦU TRỜI</Text>
      <View style={[styles.card, { backgroundColor: tokens.surface }]}>
        <View style={styles.skyRow}>
          {SKY_MODE_OPTIONS.map((opt) => {
            const selected = skyMode === opt.value;
            const previewColors = skyGradientColors(opt.value === 'auto' ? 'day' : opt.value, now);
            return (
              <Pressable
                key={opt.value}
                onPress={() => {
                  void Haptics.selectionAsync();
                  setSkyMode(opt.value as SkyMode);
                }}
                style={styles.skyItem}
              >
                <View
                  style={[
                    styles.skyPreview,
                    selected && { borderColor: tokens.accent, borderWidth: 2.5 },
                  ]}
                >
                  <LinearGradient colors={previewColors} style={StyleSheet.absoluteFill} />
                  {opt.value === 'auto' ? (
                    <View style={styles.autoBadge}>
                      <Ionicons name="time-outline" size={14} color="#1C1A2E" />
                    </View>
                  ) : null}
                </View>
                <Text style={[styles.skyLabel, { color: selected ? tokens.ink : tokens.inkSecondary }]} numberOfLines={1}>
                  {opt.title}
                </Text>
              </Pressable>
            );
          })}
        </View>
      </View>
      <Text style={[styles.footerText, { color: tokens.inkSecondary }]}>
        {skyMode === 'auto'
          ? 'Trời đổi màu và ánh sáng theo giờ thật.'
          : `Giữ cố định màu ${SKY_MODE_OPTIONS.find((o) => o.value === skyMode)?.title.toLowerCase()} cả ngày.`}
      </Text>

      {/* Companion */}
      <Text style={[styles.sectionTitle, { color: tokens.inkSecondary }]}>LINH VẬT</Text>
      <View style={[styles.card, { backgroundColor: tokens.surface }]}>
        <View style={styles.compRow}>
          {COMPANION_OPTIONS.map((opt) => {
            const selected = companion === opt.value;
            return (
              <Pressable
                key={opt.value}
                onPress={() => {
                  void Haptics.selectionAsync();
                  setCompanion(opt.value);
                }}
                style={[
                  styles.compItem,
                  { backgroundColor: tokens.softCardSurface },
                  selected && { borderColor: tokens.accent, borderWidth: 2 },
                ]}
              >
                {opt.value === 'off' ? (
                  <Ionicons name="ban-outline" size={24} color={tokens.inkSecondary} />
                ) : (
                  <CompanionView sky={sky} kind={opt.value} mood="happy" size={34} />
                )}
                <Text style={[styles.compLabel, { color: tokens.ink }]}>{opt.title}</Text>
              </Pressable>
            );
          })}
        </View>
      </View>

      {/* Workdays */}
      <Text style={[styles.sectionTitle, { color: tokens.inkSecondary }]}>NGÀY LÀM VIỆC</Text>
      <View style={[styles.card, { backgroundColor: tokens.surface }]}>
        <View style={styles.weekRow}>
          {WEEKDAYS.map((opt) => {
            const selected = data.workDays.includes(opt.weekday);
            return (
              <Pressable
                key={opt.weekday}
                onPress={() => toggleWeekday(opt.weekday)}
                style={[
                  styles.dayCircle,
                  { backgroundColor: selected ? tokens.ink : tokens.track },
                ]}
              >
                <Text style={[styles.dayCircleText, { color: selected ? tokens.inkInverse : tokens.inkSecondary }]}>
                  {opt.short}
                </Text>
              </Pressable>
            );
          })}
        </View>
      </View>
      <Text style={[styles.footerText, { color: tokens.inkSecondary }]}>
        Ngày nghỉ hay tăng ca bất chợt thì đánh dấu ngay ở màn Hôm nay.
      </Text>

      {/* Work Hours & Reminders */}
      <Text style={[styles.sectionTitle, { color: tokens.inkSecondary }]}>GIỜ LÀM & NHẮC NHỞ</Text>
      <View style={[styles.card, { backgroundColor: tokens.surface }]}>
        <Pressable onPress={() => setPickingTarget('start')} style={styles.settingRow}>
          <Text style={[styles.rowLabel, { color: tokens.ink }]}>Vào làm lúc</Text>
          <Text style={[styles.rowValue, { color: tokens.accentText }]}>
            {DayText.clock(data.workStartHour, data.workStartMinute)}
          </Text>
        </Pressable>
        <View style={[styles.divider, { backgroundColor: tokens.track }]} />
        <View style={styles.settingRow}>
          <Text style={[styles.rowLabel, { color: tokens.ink }]}>Nhắc nếu chưa có mặt</Text>
          <Switch
            value={data.remindersOn}
            onValueChange={(v) => {
              setRemindersOn(v);
              if (v) void enableRemindersPermission();
            }}
            trackColor={{ true: tokens.accent }}
          />
        </View>
        <View style={[styles.divider, { backgroundColor: tokens.track }]} />
        <Pressable onPress={() => setPickingTarget('end')} style={styles.settingRow}>
          <Text style={[styles.rowLabel, { color: tokens.ink }]}>Giờ tan làm</Text>
          <Text style={[styles.rowValue, { color: tokens.accentText }]}>
            {DayText.clock(data.workEndHour, data.workEndMinute)}
          </Text>
        </Pressable>
        <View style={[styles.divider, { backgroundColor: tokens.track }]} />
        <View style={styles.settingRow}>
          <Text style={[styles.rowLabel, { color: tokens.ink }]}>Nhắc ra về</Text>
          <Switch
            value={data.checkoutRemindersOn}
            onValueChange={(v) => {
              setCheckoutRemindersOn(v);
              if (v) void enableRemindersPermission();
            }}
            trackColor={{ true: tokens.accent }}
          />
        </View>
      </View>

      {/* Photos */}
      <Text style={[styles.sectionTitle, { color: tokens.inkSecondary }]}>ẢNH & VIDEO</Text>
      <View style={[styles.card, { backgroundColor: tokens.surface }]}>
        <View style={styles.settingRow}>
          <Text style={[styles.rowLabel, { color: tokens.ink }]}>Lưu ảnh nhẹ (800px)</Text>
          <Switch
            value={data.compactPhotos}
            onValueChange={setCompactPhotos}
            trackColor={{ true: tokens.accent }}
          />
        </View>
        <View style={[styles.divider, { backgroundColor: tokens.track }]} />
        <View style={styles.retentionBlock}>
          <Text style={[styles.rowLabel, { color: tokens.ink, marginBottom: 8 }]}>Tự xoá ảnh cũ</Text>
          <View style={styles.chipRow}>
            {RETENTION_OPTIONS.map((opt) => {
              const selected = data.photoRetentionDays === opt.value;
              return (
                <Pressable
                  key={String(opt.value)}
                  onPress={() => handleRetentionSelect(opt.value)}
                  style={[
                    styles.chip,
                    { backgroundColor: selected ? tokens.ink : tokens.track },
                  ]}
                >
                  <Text style={[styles.chipText, { color: selected ? tokens.inkInverse : tokens.inkSecondary }]}>
                    {opt.title}
                  </Text>
                </Pressable>
              );
            })}
          </View>
        </View>
      </View>

      {pickingTarget ? (
        <DateTimePicker
          value={timePickerDate}
          mode="time"
          is24Hour={true}
          display={Platform.OS === 'ios' ? 'spinner' : 'default'}
          onChange={(event, selected) => {
            if (Platform.OS === 'android') setPickingTarget(null);
            if (event.type === 'set' && selected) {
              if (pickingTarget === 'start') {
                setWorkStart(selected.getHours(), selected.getMinutes());
              } else {
                setWorkEnd(selected.getHours(), selected.getMinutes());
              }
            }
          }}
        />
      ) : null}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1 },
  content: { paddingHorizontal: 20, paddingTop: 12, paddingBottom: 32 },
  headerRow: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', marginBottom: 16 },
  title: { fontSize: 30, fontWeight: '700' },
  statusPill: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    paddingHorizontal: 12,
    paddingVertical: 6,
    borderRadius: 20,
    borderWidth: 1,
  },
  statusPillText: { fontSize: 12, fontWeight: '600' },
  sectionTitle: { fontSize: 12, fontWeight: '600', marginTop: 16, marginBottom: 6, marginLeft: 4 },
  card: { borderRadius: 20, padding: 14 },
  footerText: { fontSize: 12, marginTop: 6, marginHorizontal: 4 },
  skyRow: { flexDirection: 'row', gap: 8 },
  skyItem: { flex: 1, alignItems: 'center', gap: 6 },
  skyPreview: {
    width: '100%',
    aspectRatio: 0.75,
    borderRadius: 12,
    overflow: 'hidden',
    alignItems: 'center',
    justifyContent: 'center',
    borderWidth: 1,
    borderColor: 'rgba(255,255,255,0.2)',
  },
  autoBadge: {
    width: 24,
    height: 24,
    borderRadius: 12,
    backgroundColor: 'rgba(255,255,255,0.9)',
    alignItems: 'center',
    justifyContent: 'center',
  },
  skyLabel: { fontSize: 11, fontWeight: '600' },
  compRow: { flexDirection: 'row', gap: 10 },
  compItem: {
    flex: 1,
    borderRadius: 14,
    paddingVertical: 12,
    alignItems: 'center',
    justifyContent: 'center',
    gap: 6,
  },
  compLabel: { fontSize: 12, fontWeight: '600' },
  weekRow: { flexDirection: 'row', justifyContent: 'space-between' },
  dayCircle: { width: 40, height: 40, borderRadius: 20, alignItems: 'center', justifyContent: 'center' },
  dayCircleText: { fontSize: 13, fontWeight: '700' },
  settingRow: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', paddingVertical: 6 },
  rowLabel: { fontSize: 15, fontWeight: '500' },
  rowValue: { fontSize: 16, fontWeight: '700', fontVariant: ['tabular-nums'] },
  divider: { height: StyleSheet.hairlineWidth, marginVertical: 8 },
  retentionBlock: { paddingTop: 4 },
  chipRow: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  chip: { paddingHorizontal: 12, paddingVertical: 7, borderRadius: 14 },
  chipText: { fontSize: 12, fontWeight: '600' },
});
