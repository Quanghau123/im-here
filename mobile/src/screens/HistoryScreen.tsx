import { Ionicons } from '@expo/vector-icons';
import React, { useMemo, useState } from 'react';
import { Image, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import Svg, { Circle } from 'react-native-svg';
import { CompanionView } from '../components/CompanionView.tsx';
import { DayDetailModal } from '../components/DayDetailModal.tsx';
import { buildHistoryMonths, buildHistorySummary } from '../core/historyPlan.ts';
import { currentSky, skyTokens } from '../core/sky.ts';
import { type DayKey } from '../core/types.ts';
import { useAttendance } from '../services/attendanceStore.tsx';

const WEEKDAY_HEADERS = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

export function HistoryScreen({ now }: { now: Date }) {
  const { data, skyMode, companion, photoUri, hasVideo, currentStreak, maxStreak } = useAttendance();
  const sky = currentSky(skyMode, now);
  const tokens = skyTokens(sky);

  const streakCount = useMemo(() => currentStreak(now), [currentStreak, now]);
  const bestCount = useMemo(() => maxStreak(now), [maxStreak, now]);
  const summary = useMemo(() => buildHistorySummary(data, now), [data, now]);
  const months = useMemo(() => buildHistoryMonths(data, now), [data, now]);

  const [detailKey, setDetailKey] = useState<DayKey | null>(null);

  return (
    <ScrollView style={styles.root} contentContainerStyle={styles.content} showsVerticalScrollIndicator={false}>
      <View style={styles.headerRow}>
        <Text style={[styles.title, { color: tokens.ink }]}>Lịch sử</Text>
        <View style={[styles.streakPill, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}>
          <Ionicons name="flame" size={15} color={tokens.accent} />
          <Text style={[styles.streakText, { color: tokens.ink }]}>
            {streakCount} ngày · Kỷ lục {bestCount}
          </Text>
        </View>
      </View>

      {/* Month Summary Card */}
      <View style={[styles.summaryCard, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}>
        <View style={styles.summaryTop}>
          <View style={styles.summaryLeft}>
            <View style={styles.ratioRingWrap}>
              <Svg width={56} height={56} viewBox="0 0 56 56">
                <Circle cx="28" cy="28" r="23" stroke={tokens.track} strokeWidth="5" fill="none" />
                <Circle
                  cx="28"
                  cy="28"
                  r="23"
                  stroke={tokens.accent}
                  strokeWidth="5"
                  fill="none"
                  strokeDasharray={`${2 * Math.PI * 23}`}
                  strokeDashoffset={`${2 * Math.PI * 23 * (1 - summary.attendanceRatio)}`}
                  strokeLinecap="round"
                  transform="rotate(-90 28 28)"
                />
              </Svg>
              <View style={StyleSheet.absoluteFill}>
                <View style={styles.ratioCenter}>
                  <Text style={[styles.ratioText, { color: tokens.ink }]}>
                    {summary.presentDays}/{summary.requiredDays}
                  </Text>
                </View>
              </View>
            </View>
            <View>
              <Text style={[styles.summaryTitle, { color: tokens.ink }]}>Nhịp tháng {summary.month}</Text>
              <Text style={[styles.summarySub, { color: tokens.inkSecondary }]}>
                {summary.presentDays}/{summary.requiredDays} ngày có mặt
              </Text>
            </View>
          </View>

          {summary.earlyBadgeText ? (
            <View style={[styles.earlyBadge, { backgroundColor: tokens.accentRingFill }]}>
              <Text style={[styles.earlyBadgeText, { color: tokens.accentText }]}>{summary.earlyBadgeText}</Text>
            </View>
          ) : null}
        </View>

        <View style={styles.statsRow}>
          <View style={[styles.statCol, { backgroundColor: tokens.surface }]}>
            <Text style={[styles.statLabel, { color: tokens.inkSecondary }]}>Giờ đến TB</Text>
            <Text style={[styles.statValue, { color: tokens.ink }]}>{summary.averageArrivalText}</Text>
          </View>
          <View style={[styles.statCol, { backgroundColor: tokens.surface }]}>
            <Text style={[styles.statLabel, { color: tokens.inkSecondary }]}>Giờ làm TB</Text>
            <Text style={[styles.statValue, { color: tokens.ink }]}>{summary.averageWorkedText}</Text>
          </View>
        </View>
      </View>

      {months.length === 0 ? (
        <View style={[styles.emptyCard, { backgroundColor: tokens.softCardSurface, borderColor: tokens.softCardBorder }]}>
          <Text style={[styles.emptyText, { color: tokens.inkSecondary }]}>Lần có mặt đầu tiên sẽ hiện ở đây.</Text>
        </View>
      ) : (
        months.map((m) => {
          const totalCells = m.leadingBlanks + m.days.length;
          const trailingBlanks = (7 - (totalCells % 7)) % 7;
          return (
            <View
              key={m.id}
              style={[styles.monthCard, { backgroundColor: tokens.softCardSurface, borderColor: tokens.softCardBorder }]}
            >
              <View style={styles.monthHeader}>
                <Text style={[styles.monthTitle, { color: tokens.ink }]}>{m.title}</Text>
                <View style={styles.monthRight}>
                  <View style={[styles.miniBarTrack, { backgroundColor: tokens.track }]}>
                    <View style={[styles.miniBarFill, { backgroundColor: tokens.accent, width: `${m.attendanceRatio * 100}%` }]} />
                  </View>
                  <Text style={[styles.monthCount, { color: tokens.inkSecondary }]}>
                    {m.presentDays}/{m.requiredDays} ngày
                  </Text>
                </View>
              </View>

              {m.showsFullMonthStamp ? (
                <View style={[styles.stampPill, { backgroundColor: tokens.accentRingFill }]}>
                  {companion !== 'off' ? (
                    <CompanionView sky={sky} kind={companion} mood="joy" size={28} hasCrown />
                  ) : null}
                  <Text style={[styles.stampText, { color: tokens.accentText }]}>
                    Trọn tháng {m.month} · Đủ {m.presentDays}/{m.requiredDays} ngày làm
                  </Text>
                </View>
              ) : null}

              <View style={styles.weekRow}>
                {WEEKDAY_HEADERS.map((wd) => (
                  <Text key={wd} style={[styles.weekHeaderCell, { color: tokens.inkSecondary }]}>
                    {wd}
                  </Text>
                ))}
              </View>

              <View style={styles.grid}>
                {Array.from({ length: m.leadingBlanks }).map((_, idx) => (
                  <View key={`lb-${idx}`} style={styles.cellSlot} />
                ))}

                {m.days.map((d) => {
                  if (d.kind.type === 'photo') {
                    const uri = photoUri(d.kind.checkIn.photoFile);
                    const outUri = d.kind.checkIn.checkOut?.photoFile ? photoUri(d.kind.checkIn.checkOut.photoFile) : null;
                    return (
                      <View key={d.key} style={styles.cellSlot}>
                        {outUri ? (
                          <Image
                            source={{ uri: outUri }}
                            style={[styles.cellCard, styles.stackedOutCard]}
                            resizeMode="cover"
                          />
                        ) : null}
                        <Pressable
                          onPress={() => setDetailKey(d.key)}
                          style={[styles.cellCard, { backgroundColor: tokens.viewfinderBg }]}
                        >
                          {uri ? <Image source={{ uri }} style={StyleSheet.absoluteFill} resizeMode="cover" /> : null}
                          <View style={styles.cellDayOverlay}>
                            <Text style={styles.cellDayWhite}>{d.day}</Text>
                          </View>
                          {hasVideo(d.key) ? (
                            <View style={styles.cellVideoDot}>
                              <Ionicons name="play" size={8} color="#FFFFFF" />
                            </View>
                          ) : null}
                        </Pressable>
                      </View>
                    );
                  }

                  if (d.kind.type === 'off') {
                    return (
                      <View key={d.key} style={styles.cellSlot}>
                        <View style={[styles.cellCard, styles.cellCenter, { backgroundColor: tokens.surface }]}>
                          <Ionicons name="moon" size={14} color={tokens.inkSecondary} />
                          <Text style={[styles.cellNumSmall, { color: tokens.inkSecondary }]}>{d.day}</Text>
                        </View>
                      </View>
                    );
                  }

                  if (d.kind.type === 'today') {
                    return (
                      <View key={d.key} style={styles.cellSlot}>
                        <View
                          style={[
                            styles.cellCard,
                            styles.cellCenter,
                            { borderColor: tokens.accent, borderWidth: 1.5, borderStyle: 'dashed' },
                          ]}
                        >
                          <Text style={[styles.cellNumBold, { color: tokens.ink }]}>{d.day}</Text>
                        </View>
                      </View>
                    );
                  }

                  if (d.kind.type === 'missed') {
                    return (
                      <View key={d.key} style={styles.cellSlot}>
                        <View style={[styles.cellCard, styles.cellCenter, { borderColor: tokens.track, borderWidth: 1 }]}>
                          <Text style={[styles.cellNumRegular, { color: tokens.inkSecondary }]}>{d.day}</Text>
                        </View>
                      </View>
                    );
                  }

                  return (
                    <View key={d.key} style={styles.cellSlot}>
                      <View style={[styles.cellCard, styles.cellCenter]}>
                        <Text style={[styles.cellNumRegular, { color: tokens.inkSecondary }]}>{d.day}</Text>
                      </View>
                    </View>
                  );
                })}

                {Array.from({ length: trailingBlanks }).map((_, idx) => (
                  <View key={`tb-${idx}`} style={styles.cellSlot} />
                ))}
              </View>
            </View>
          );
        })
      )}

      <DayDetailModal dayKey={detailKey} onClose={() => setDetailKey(null)} />
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1 },
  content: { paddingHorizontal: 20, paddingTop: 12, paddingBottom: 28, gap: 14 },
  headerRow: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' },
  title: { fontSize: 30, fontWeight: '700' },
  streakPill: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 5,
    paddingHorizontal: 12,
    paddingVertical: 6,
    borderRadius: 20,
    borderWidth: 1,
  },
  streakText: { fontSize: 13, fontWeight: '600' },
  summaryCard: { borderRadius: 26, padding: 16, borderWidth: 1, gap: 14 },
  summaryTop: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' },
  summaryLeft: { flexDirection: 'row', alignItems: 'center', gap: 12 },
  ratioRingWrap: { width: 56, height: 56 },
  ratioCenter: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  ratioText: { fontSize: 12, fontWeight: '700', fontVariant: ['tabular-nums'] },
  summaryTitle: { fontSize: 18, fontWeight: '700' },
  summarySub: { fontSize: 13, marginTop: 2 },
  earlyBadge: { paddingHorizontal: 10, paddingVertical: 5, borderRadius: 14 },
  earlyBadgeText: { fontSize: 12, fontWeight: '700' },
  statsRow: { flexDirection: 'row', gap: 10 },
  statCol: { flex: 1, borderRadius: 16, padding: 12, alignItems: 'center' },
  statLabel: { fontSize: 12, fontWeight: '500' },
  statValue: { fontSize: 20, fontWeight: '700', marginTop: 2, fontVariant: ['tabular-nums'] },
  emptyCard: { borderRadius: 22, padding: 28, borderWidth: 1, alignItems: 'center' },
  emptyText: { fontSize: 15 },
  monthCard: { borderRadius: 22, padding: 12, borderWidth: 1, gap: 10 },
  monthHeader: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', paddingHorizontal: 4 },
  monthTitle: { fontSize: 18, fontWeight: '700' },
  monthRight: { flexDirection: 'row', alignItems: 'center', gap: 8 },
  miniBarTrack: { width: 48, height: 5, borderRadius: 3, overflow: 'hidden' },
  miniBarFill: { height: 5, borderRadius: 3 },
  monthCount: { fontSize: 12, fontWeight: '600', fontVariant: ['tabular-nums'] },
  stampPill: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 8,
    paddingHorizontal: 12,
    paddingVertical: 6,
    borderRadius: 16,
  },
  stampText: { fontSize: 12, fontWeight: '700' },
  weekRow: { flexDirection: 'row' },
  weekHeaderCell: { flex: 1, textAlign: 'center', fontSize: 11, fontWeight: '600' },
  grid: { flexDirection: 'row', flexWrap: 'wrap' },
  cellSlot: { width: '14.2857%', padding: 3, aspectRatio: 0.75, position: 'relative' },
  cellCard: { flex: 1, borderRadius: 10, overflow: 'hidden' },
  stackedOutCard: {
    position: 'absolute',
    top: 5,
    left: 5,
    right: 1,
    bottom: 1,
    transform: [{ rotate: '6deg' }],
    opacity: 0.75,
  },
  cellCenter: { alignItems: 'center', justifyContent: 'center', gap: 2 },
  cellDayOverlay: {
    position: 'absolute',
    top: 3,
    left: 4,
    backgroundColor: 'rgba(0,0,0,0.45)',
    borderRadius: 5,
    paddingHorizontal: 4,
    paddingVertical: 1,
  },
  cellDayWhite: { color: '#FFFFFF', fontSize: 10, fontWeight: '700' },
  cellVideoDot: {
    position: 'absolute',
    bottom: 3,
    right: 3,
    width: 14,
    height: 14,
    borderRadius: 7,
    backgroundColor: 'rgba(0,0,0,0.5)',
    alignItems: 'center',
    justifyContent: 'center',
  },
  cellNumSmall: { fontSize: 10, fontWeight: '600' },
  cellNumBold: { fontSize: 12, fontWeight: '700' },
  cellNumRegular: { fontSize: 12, fontWeight: '400' },
});
