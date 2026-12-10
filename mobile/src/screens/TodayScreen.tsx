import { Ionicons } from '@expo/vector-icons';
import * as Haptics from 'expo-haptics';
import { LinearGradient } from 'expo-linear-gradient';
import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  Alert,
  Animated,
  Image,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  View,
} from 'react-native';
import Svg, { Circle } from 'react-native-svg';
import { CompanionView } from '../components/CompanionView.tsx';
import { DayDetailModal } from '../components/DayDetailModal.tsx';
import { type CameraCaptureResult, SelfieCameraModal } from '../components/SelfieCameraModal.tsx';
import * as DayText from '../core/dayText.ts';
import { buildFilmStripItems, type FilmItem } from '../core/filmStripPlan.ts';
import { currentSky, skyTokens } from '../core/sky.ts';
import { minutesFromStart, weekWorkedMinutes, workedMinutes } from '../core/streakRules.ts';
import { buildTodayState, todayActionTitle, todayFooterLine } from '../core/todayState.ts';
import { dayKeyForDate, type DayKey } from '../core/types.ts';
import { useAttendance } from '../services/attendanceStore.tsx';
import { useSocial } from '../services/socialService.tsx';

const HOLD_DURATION_MS = 1000;
const TODAY_CARD_W = 216;
const TODAY_CARD_H = 308;
const PAST_CARD_W = 168;
const PAST_CARD_H = 240;

export function TodayScreen({ now }: { now: Date }) {
  const {
    data,
    skyMode,
    companion,
    photoUri,
    hasVideo,
    currentStreak,
    maxStreak,
    checkInPhoto,
    checkInVideo,
    checkOutPhoto,
    checkOutVideo,
    toggleOff,
    toggleOvertime,
  } = useAttendance();
  const { session, publishMoment } = useSocial();

  const sky = currentSky(skyMode, now);
  const tokens = skyTokens(sky);
  const todayState = useMemo(() => buildTodayState(data, now), [data, now]);
  const streakCount = useMemo(() => currentStreak(now), [currentStreak, now]);
  const bestCount = useMemo(() => maxStreak(now), [maxStreak, now]);
  const filmItems = useMemo(() => buildFilmStripItems(data, now), [data, now]);
  const weekWorked = useMemo(() => weekWorkedMinutes(data, now, now), [data, now]);

  const todayKey = dayKeyForDate(now);
  const todayCheckIn = data.checkins[todayKey];
  const minsFromStart = todayCheckIn ? minutesFromStart(new Date(todayCheckIn.time), data) : null;

  const [cameraOpen, setCameraOpen] = useState(false);
  const [detailKey, setDetailKey] = useState<DayKey | null>(null);
  const [holdProgress, setHoldProgress] = useState(0);
  const holdTimerRef = useRef<ReturnType<typeof setInterval> | null>(null);
  const holdStartRef = useRef<number | null>(null);
  const lightHapticFiredRef = useRef(false);
  const cardScale = useRef(new Animated.Value(1)).current;
  const scrollRef = useRef<React.ComponentRef<typeof ScrollView>>(null);

  useEffect(() => {
    const todayIndex = filmItems.findIndex((i) => i.type === 'today');
    if (todayIndex > 0) {
      const targetX = Math.max(0, todayIndex * (PAST_CARD_W + 14) - 40);
      setTimeout(() => scrollRef.current?.scrollTo({ x: targetX, animated: false }), 50);
    }
  }, [filmItems.length]);

  const clearHold = () => {
    if (holdTimerRef.current) {
      clearInterval(holdTimerRef.current);
      holdTimerRef.current = null;
    }
    holdStartRef.current = null;
    lightHapticFiredRef.current = false;
    setHoldProgress(0);
    Animated.spring(cardScale, { toValue: 1, useNativeDriver: true }).start();
  };

  const openCameraForAction = () => {
    if (todayState.canHoldToCheckOut && !todayState.isNearWorkEnd) {
      Alert.alert(
        'Ra về sớm?',
        'Chưa tới giờ tan làm. Bạn muốn ghi nhận ra về bây giờ không?',
        [
          { text: 'Chưa', style: 'cancel' },
          { text: 'Ra về', onPress: () => setCameraOpen(true) },
        ]
      );
      return;
    }
    setCameraOpen(true);
  };

  const onHoldStart = () => {
    if (!todayState.canHold) return;
    holdStartRef.current = Date.now();
    lightHapticFiredRef.current = false;
    Animated.spring(cardScale, { toValue: 0.96, useNativeDriver: true }).start();

    holdTimerRef.current = setInterval(() => {
      if (!holdStartRef.current) return;
      const elapsed = Date.now() - holdStartRef.current;
      if (elapsed >= 120 && !lightHapticFiredRef.current) {
        lightHapticFiredRef.current = true;
        void Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light);
      }
      const ratio = Math.min(1, elapsed / HOLD_DURATION_MS);
      setHoldProgress(ratio);
      if (elapsed >= HOLD_DURATION_MS) {
        clearHold();
        void Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
        openCameraForAction();
      }
    }, 30);
  };

  const handleCaptured = async (result: CameraCaptureResult) => {
    setCameraOpen(false);
    try {
      const captureTime = new Date();
      if (todayState.canHoldToCheckOut) {
        if (result.type === 'photo') {
          await checkOutPhoto(result.uri, result.width, result.height, captureTime);
        } else {
          await checkOutVideo(result.uri, captureTime);
        }
      } else {
        if (result.type === 'photo') {
          await checkInPhoto(result.uri, result.width, result.height, captureTime);
        } else {
          await checkInVideo(result.uri, captureTime);
        }
      }
      void Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);

      // Tự động chia sẻ ảnh/video vừa chụp ở tab Hôm nay tới tất cả bạn bè.
      if (session) {
        const autoCaption = todayState.canHoldToCheckOut ? 'Ra về rồi' : 'Có mặt';
        void publishMoment({
          uri: result.uri,
          mediaType: result.type,
          caption: autoCaption,
          recipientIds: null,
        }).catch(() => {});
      }
    } catch (err) {
      Alert.alert('Không lưu được', err instanceof Error ? err.message : 'Vui lòng thử lại.');
    }
  };

  const handleSecondaryAction = () => {
    if (!todayState.action) return;
    void Haptics.selectionAsync();
    if (todayState.action === 'markOff' || todayState.action === 'cancelOff') {
      toggleOff(now);
    } else {
      toggleOvertime(now);
    }
  };

  const startMin = data.workStartHour * 60 + data.workStartMinute;
  const endMin = data.workEndHour * 60 + data.workEndMinute;
  const nowMin = now.getHours() * 60 + now.getMinutes();
  const timelineRatio = endMin > startMin ? Math.min(1, Math.max(0, (nowMin - startMin) / (endMin - startMin))) : 0;
  const showTimeline = todayState.kind !== 'off' && todayState.kind !== 'notWorkDay';

  const workedToday = todayCheckIn ? workedMinutes(todayCheckIn) : null;
  const inTime = todayCheckIn ? new Date(todayCheckIn.time) : null;
  const elapsedTodayMin = inTime
    ? Math.max(0, Math.floor((now.getTime() - inTime.getTime()) / 60_000))
    : 0;
  const scheduledDayMin = Math.max(60, endMin - startMin);
  const ringRatio =
    todayState.kind === 'checkedOut'
      ? 1
      : todayState.kind === 'checkedIn'
        ? Math.min(1, elapsedTodayMin / scheduledDayMin)
        : 0;

  return (
    <View style={styles.root}>
      {/* Top Date & Streak */}
      <View style={styles.topRow}>
        <Text style={[styles.dateText, { color: tokens.ink }]}>{DayText.longDate(now)}</Text>
        <View style={[styles.streakPill, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}>
          <Ionicons name="flame" size={16} color={tokens.accent} />
          <Text style={[styles.streakText, { color: tokens.ink }]}>
            {streakCount > 0 ? `${streakCount} ngày` : 'Chưa có streak'}
          </Text>
        </View>
      </View>

      {/* Workday Rhythm Card */}
      <View style={[styles.rhythmCard, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}>
        <View style={styles.rhythmMain}>
          <View style={styles.rhythmLeft}>
            <Text style={[styles.statusText, { color: tokens.inkSecondary }]}>{todayState.status}</Text>
            <Text style={[styles.bigClock, { color: tokens.ink }]}>{todayState.bigDisplay}</Text>
          </View>

          <View style={styles.ringWrap}>
            {todayState.kind === 'off' || todayState.kind === 'notWorkDay' ? (
              <View style={[styles.ringCenter, { backgroundColor: tokens.surface }]}>
                <Ionicons name="moon" size={26} color={tokens.inkSecondary} />
              </View>
            ) : todayState.kind === 'checkedIn' || todayState.kind === 'checkedOut' ? (
              <View style={styles.ringSvgWrap}>
                <Svg width={68} height={68} viewBox="0 0 68 68">
                  <Circle cx="34" cy="34" r="29" stroke={tokens.track} strokeWidth="5" fill={todayState.kind === 'checkedOut' ? tokens.accentRingFill : 'none'} />
                  <Circle
                    cx="34"
                    cy="34"
                    r="29"
                    stroke={tokens.accent}
                    strokeWidth="5"
                    fill="none"
                    strokeDasharray={`${2 * Math.PI * 29}`}
                    strokeDashoffset={`${2 * Math.PI * 29 * (1 - ringRatio)}`}
                    strokeLinecap="round"
                    transform="rotate(-90 34 34)"
                  />
                </Svg>
                <View style={StyleSheet.absoluteFill}>
                  <View style={styles.ringOverlay}>
                    {todayState.kind === 'checkedOut' ? (
                      <Ionicons name="checkmark" size={24} color={tokens.accentText} />
                    ) : (
                      <>
                        <Text style={[styles.ringClock, { color: tokens.ink }]}>
                          {DayText.clock(Math.floor(elapsedTodayMin / 60), elapsedTodayMin % 60)}
                        </Text>
                        <Text style={[styles.ringSub, { color: tokens.inkSecondary }]}>đã làm</Text>
                      </>
                    )}
                  </View>
                </View>
              </View>
            ) : (
              <View style={[styles.ringCenter, { backgroundColor: tokens.accentRingFill }]}>
                {companion !== 'off' ? (
                  <CompanionView
                    sky={sky}
                    kind={companion}
                    mood={sky === 'night' ? 'sleeping' : 'waiting'}
                    size={46}
                  />
                ) : (
                  <Ionicons name="sunny-outline" size={26} color={tokens.accentText} />
                )}
              </View>
            )}
          </View>
        </View>

        {showTimeline ? (
          <View style={styles.timelineWrap}>
            <View style={[styles.timelineTrack, { backgroundColor: tokens.track }]}>
              <View style={[styles.timelineFill, { backgroundColor: tokens.accent, width: `${timelineRatio * 100}%` }]} />
              <View
                style={[
                  styles.timelineDot,
                  { backgroundColor: tokens.accent, left: `${timelineRatio * 100}%`, borderColor: tokens.isDark ? '#1C1A2E' : '#FFFFFF' },
                ]}
              />
            </View>
            <View style={styles.timelineLabels}>
              <Text style={[styles.timelineLabel, { color: tokens.inkSecondary }]}>
                {inTime ? `Vào ${DayText.clockFromDate(inTime)}` : `Vào ${DayText.clock(data.workStartHour, data.workStartMinute)}`}
              </Text>
              <Text style={[styles.timelineLabel, { color: tokens.inkSecondary }]}>
                Tuần {DayText.shortDuration(weekWorked)}
              </Text>
              <Text style={[styles.timelineLabel, { color: tokens.inkSecondary }]}>
                {todayCheckIn?.checkOut
                  ? `Ra ${DayText.clockFromDate(new Date(todayCheckIn.checkOut.time))}`
                  : `Tan ${DayText.clock(data.workEndHour, data.workEndMinute)}`}
              </Text>
            </View>
          </View>
        ) : null}
      </View>

      {/* Film Strip */}
      <View style={styles.stripArea}>
        <ScrollView
          ref={scrollRef}
          horizontal
          showsHorizontalScrollIndicator={false}
          contentContainerStyle={styles.stripContent}
        >
          {filmItems.map((item) => {
            if (item.type === 'today') {
              const inPhoto = todayCheckIn ? photoUri(todayCheckIn.photoFile) : null;
              const outPhoto = todayCheckIn?.checkOut?.photoFile ? photoUri(todayCheckIn.checkOut.photoFile) : null;
              const isChecked = todayState.kind === 'checkedIn' || todayState.kind === 'checkedOut';
              const holdLabel =
                todayState.kind === 'checkedIn'
                  ? todayState.isNearWorkEnd
                    ? 'Giữ để ra về'
                    : 'Giữ để ra về khi tan làm'
                  : 'Giữ 1s để có mặt';

              return (
                <View key={item.id} style={styles.todaySlot}>
                  {isChecked && companion !== 'off' ? (
                    <View style={styles.perchedCompanion}>
                      <CompanionView sky={sky} kind={companion} mood="happy" size={44} isPerched />
                    </View>
                  ) : null}
                  <Animated.View style={{ transform: [{ scale: cardScale }] }}>
                    <Pressable
                      onPressIn={onHoldStart}
                      onPressOut={clearHold}
                      onPress={() => {
                        if (!todayState.canHold && todayCheckIn) {
                          setDetailKey(todayKey);
                        }
                      }}
                      style={[
                        styles.todayCard,
                        {
                          backgroundColor: tokens.viewfinderBg,
                          borderColor: holdProgress > 0 ? tokens.accent : tokens.viewfinderBorder,
                          borderWidth: holdProgress > 0 ? 4 : 1.5,
                        },
                      ]}
                      accessibilityRole="button"
                      accessibilityLabel={todayState.canHold ? holdLabel : 'Xem ảnh hôm nay'}
                    >
                      {outPhoto && inPhoto ? (
                        <Image source={{ uri: outPhoto }} style={[StyleSheet.absoluteFill, { opacity: 0.35 }]} resizeMode="cover" />
                      ) : null}

                      {todayState.kind === 'off' ? (
                        <View style={styles.cardCenter}>
                          <Ionicons name="moon" size={38} color="#FFFFFF" />
                          <Text style={styles.cardTitleWhite}>Nghỉ</Text>
                        </View>
                      ) : inPhoto ? (
                        <>
                          <Image source={{ uri: inPhoto }} style={StyleSheet.absoluteFill} resizeMode="cover" />
                          {hasVideo(todayKey) ? (
                            <View style={styles.videoBadge}>
                              <Ionicons name="play" size={12} color="#FFFFFF" />
                            </View>
                          ) : null}
                          <LinearGradient
                            colors={['transparent', 'rgba(0,0,0,0.68)']}
                            style={styles.cardScrim}
                            start={{ x: 0, y: 0 }}
                            end={{ x: 0, y: 1 }}
                          >
                            <Text style={styles.cardTitleWhite}>
                              {todayState.kind === 'checkedOut' && todayCheckIn?.checkOut
                                ? `${DayText.clockFromDate(new Date(todayCheckIn.time))} → ${DayText.clockFromDate(new Date(todayCheckIn.checkOut.time))}`
                                : 'Hôm nay'}
                            </Text>
                            <Text style={styles.cardSubWhite}>
                              {todayState.kind === 'checkedOut'
                                ? `Hôm nay${workedToday !== null ? ` · ${DayText.shortDuration(workedToday)}` : ''}`
                                : holdLabel}
                            </Text>
                          </LinearGradient>
                        </>
                      ) : (
                        <View style={styles.cardCenter}>
                          <Ionicons name="camera-outline" size={38} color="rgba(255,255,255,0.9)" />
                          <Text style={styles.cardTitleWhite}>{holdLabel}</Text>
                          {holdProgress > 0 ? (
                            <View style={styles.holdBarTrack}>
                              <View style={[styles.holdBarFill, { width: `${holdProgress * 100}%` }]} />
                            </View>
                          ) : null}
                        </View>
                      )}
                    </Pressable>
                  </Animated.View>
                </View>
              );
            }

            return <PastOrNextCard key={item.id} item={item} tokens={tokens} photoUri={photoUri} hasVideo={hasVideo} onOpenDetail={setDetailKey} />;
          })}
        </ScrollView>
      </View>

      {/* Footer */}
      <View style={styles.footerWrap}>
        {todayState.action ? (
          <Pressable
            onPress={handleSecondaryAction}
            style={[styles.actionBtn, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}
          >
            <Text style={[styles.actionBtnText, { color: tokens.ink }]}>{todayActionTitle(todayState.action)}</Text>
          </Pressable>
        ) : (
          <View style={[styles.footerPill, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}>
            <Text style={[styles.footerPillText, { color: tokens.inkSecondary }]}>
              {todayFooterLine(todayState, minsFromStart, sky, bestCount)}
            </Text>
          </View>
        )}
      </View>

      <SelfieCameraModal visible={cameraOpen} onCancel={() => setCameraOpen(false)} onCaptured={handleCaptured} />
      <DayDetailModal dayKey={detailKey} onClose={() => setDetailKey(null)} />
    </View>
  );
}

function PastOrNextCard({
  item,
  tokens,
  photoUri,
  hasVideo,
  onOpenDetail,
}: {
  item: FilmItem;
  tokens: ReturnType<typeof skyTokens>;
  photoUri: (f: string | null | undefined) => string | null;
  hasVideo: (key: DayKey) => boolean;
  onOpenDetail: (key: DayKey) => void;
}) {
  if (item.type === 'next') {
    return (
      <View style={[styles.pastCard, styles.nextCard, { borderColor: tokens.inkSecondary, backgroundColor: tokens.softCardSurface }]}>
        <Text style={[styles.nextLabel, { color: tokens.inkSecondary }]}>{item.label}</Text>
      </View>
    );
  }

  if (item.type === 'photo') {
    const uri = photoUri(item.checkIn.photoFile);
    return (
      <Pressable onPress={() => onOpenDetail(item.key)} style={[styles.pastCard, { backgroundColor: tokens.viewfinderBg }]}>
        {uri ? <Image source={{ uri }} style={StyleSheet.absoluteFill} resizeMode="cover" /> : null}
        {hasVideo(item.key) ? (
          <View style={styles.videoBadge}>
            <Ionicons name="play" size={11} color="#FFFFFF" />
          </View>
        ) : null}
        <LinearGradient colors={['transparent', 'rgba(0,0,0,0.65)']} style={styles.cardScrim}>
          <Text style={styles.pastCardTitle}>{item.label}</Text>
          <Text style={styles.pastCardSub}>{DayText.clockFromDate(new Date(item.checkIn.time))}</Text>
        </LinearGradient>
      </Pressable>
    );
  }

  if (item.type === 'today') return null;

  return (
    <View style={[styles.pastCard, styles.statePastCard, { backgroundColor: tokens.softCardSurface, borderColor: tokens.softCardBorder }]}>
      <Ionicons name={item.type === 'off' ? 'moon' : 'remove-circle-outline'} size={24} color={tokens.inkSecondary} />
      <Text style={[styles.pastLabelDark, { color: tokens.ink }]}>{item.label}</Text>
      <Text style={[styles.pastSubDark, { color: tokens.inkSecondary }]}>{item.type === 'off' ? 'Nghỉ' : 'Vắng'}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, paddingTop: 12, paddingBottom: 12 },
  topRow: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 24,
    marginBottom: 14,
  },
  dateText: { fontSize: 17, fontWeight: '600' },
  streakPill: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    paddingHorizontal: 12,
    paddingVertical: 6,
    borderRadius: 20,
    borderWidth: 1,
  },
  streakText: { fontSize: 13, fontWeight: '600' },
  rhythmCard: {
    marginHorizontal: 24,
    borderRadius: 26,
    padding: 18,
    borderWidth: 1,
  },
  rhythmMain: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' },
  rhythmLeft: { flex: 1, paddingRight: 12 },
  statusText: { fontSize: 15, fontWeight: '500', marginBottom: 4 },
  bigClock: { fontSize: 48, fontWeight: '700', letterSpacing: -1.5, fontVariant: ['tabular-nums'] },
  ringWrap: { width: 68, height: 68, alignItems: 'center', justifyContent: 'center' },
  ringCenter: { width: 68, height: 68, borderRadius: 34, alignItems: 'center', justifyContent: 'center' },
  ringSvgWrap: { width: 68, height: 68 },
  ringOverlay: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  ringClock: { fontSize: 13, fontWeight: '700', fontVariant: ['tabular-nums'] },
  ringSub: { fontSize: 10 },
  timelineWrap: { marginTop: 14 },
  timelineTrack: { height: 5, borderRadius: 3, overflow: 'visible', justifyContent: 'center' },
  timelineFill: { height: 5, borderRadius: 3 },
  timelineDot: {
    position: 'absolute',
    width: 11,
    height: 11,
    borderRadius: 6,
    borderWidth: 2,
    marginLeft: -5.5,
  },
  timelineLabels: { flexDirection: 'row', justifyContent: 'space-between', marginTop: 6 },
  timelineLabel: { fontSize: 12, fontWeight: '500', fontVariant: ['tabular-nums'] },
  stripArea: { flex: 1, justifyContent: 'center', marginVertical: 10 },
  stripContent: { alignItems: 'center', paddingHorizontal: 24, gap: 14 },
  todaySlot: { alignItems: 'center', position: 'relative' },
  perchedCompanion: { marginBottom: -14, zIndex: 2 },
  todayCard: {
    width: TODAY_CARD_W,
    height: TODAY_CARD_H,
    borderRadius: 32,
    overflow: 'hidden',
    justifyContent: 'center',
    alignItems: 'center',
  },
  pastCard: {
    width: PAST_CARD_W,
    height: PAST_CARD_H,
    borderRadius: 26,
    overflow: 'hidden',
    justifyContent: 'flex-end',
  },
  nextCard: {
    borderWidth: 1.5,
    borderStyle: 'dashed',
    justifyContent: 'center',
    alignItems: 'center',
  },
  nextLabel: { fontSize: 16, fontWeight: '600' },
  statePastCard: {
    borderWidth: 1,
    justifyContent: 'center',
    alignItems: 'center',
    gap: 6,
  },
  pastLabelDark: { fontSize: 14, fontWeight: '600' },
  pastSubDark: { fontSize: 12 },
  cardCenter: { alignItems: 'center', justifyContent: 'center', paddingHorizontal: 18, gap: 12 },
  cardTitleWhite: { color: '#FFFFFF', fontSize: 16, fontWeight: '700', textAlign: 'center' },
  cardSubWhite: { color: 'rgba(255,255,255,0.82)', fontSize: 12, marginTop: 2 },
  cardScrim: { position: 'absolute', left: 0, right: 0, bottom: 0, padding: 16, paddingTop: 40 },
  pastCardTitle: { color: '#FFFFFF', fontSize: 14, fontWeight: '700' },
  pastCardSub: { color: 'rgba(255,255,255,0.8)', fontSize: 12, marginTop: 2 },
  videoBadge: {
    position: 'absolute',
    top: 12,
    right: 12,
    width: 24,
    height: 24,
    borderRadius: 12,
    backgroundColor: 'rgba(0,0,0,0.45)',
    alignItems: 'center',
    justifyContent: 'center',
  },
  holdBarTrack: {
    width: 120,
    height: 6,
    borderRadius: 3,
    backgroundColor: 'rgba(255,255,255,0.2)',
    overflow: 'hidden',
  },
  holdBarFill: { height: 6, backgroundColor: '#F26B33', borderRadius: 3 },
  footerWrap: { alignItems: 'center', paddingHorizontal: 24 },
  actionBtn: {
    minHeight: 44,
    paddingHorizontal: 22,
    borderRadius: 22,
    borderWidth: 1,
    justifyContent: 'center',
    alignItems: 'center',
  },
  actionBtnText: { fontSize: 15, fontWeight: '600' },
  footerPill: {
    paddingHorizontal: 16,
    paddingVertical: 10,
    borderRadius: 20,
    borderWidth: 1,
  },
  footerPillText: { fontSize: 13, fontWeight: '500', textAlign: 'center' },
});
