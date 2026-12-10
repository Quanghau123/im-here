import { Ionicons } from '@expo/vector-icons';
import DateTimePicker from '@react-native-community/datetimepicker';
import { LinearGradient } from 'expo-linear-gradient';
import { useVideoPlayer, VideoView } from 'expo-video';
import React, { useEffect, useState } from 'react';
import { Alert, Image, Modal, Platform, Pressable, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import * as DayText from '../core/dayText.ts';
import { workedMinutes } from '../core/streakRules.ts';
import { arrivalText } from '../core/todayState.ts';
import { dateForDayKey, type CheckIn, type DayKey, type PhotoKind } from '../core/types.ts';
import { useAttendance } from '../services/attendanceStore.tsx';

interface DayDetailModalProps {
  dayKey: DayKey | null;
  onClose: () => void;
}

function LoopingVideo({ uri }: { uri: string }) {
  const player = useVideoPlayer(uri, (p) => {
    p.loop = true;
    p.muted = true;
    p.play();
  });

  return <VideoView player={player} style={StyleSheet.absoluteFill} contentFit="cover" nativeControls={false} />;
}

export function DayDetailModal({ dayKey, onClose }: DayDetailModalProps) {
  const { data, photoUri, videoUri, setCheckOutTime } = useAttendance();
  const [activeKind, setActiveKind] = useState<PhotoKind>('checkIn');
  const [pickingTime, setPickingTime] = useState(false);
  const [draftTime, setDraftTime] = useState(new Date());

  const checkIn: CheckIn | undefined = dayKey ? data.checkins[dayKey] : undefined;

  useEffect(() => {
    setActiveKind('checkIn');
    setPickingTime(false);
  }, [dayKey]);

  if (!dayKey || !checkIn) return null;

  const dayDate = dateForDayKey(dayKey) ?? new Date(checkIn.time);
  const inDate = new Date(checkIn.time);
  const outDate = checkIn.checkOut ? new Date(checkIn.checkOut.time) : null;
  const worked = workedMinutes(checkIn);
  const hasOutPhoto = Boolean(checkIn.checkOut?.photoFile);

  const showingOut = activeKind === 'checkOut' && hasOutPhoto;
  const activePhotoFile = showingOut ? checkIn.checkOut?.photoFile : checkIn.photoFile;
  const imgUri = photoUri(activePhotoFile);
  const vidUri = videoUri(dayKey, showingOut ? 'checkOut' : 'checkIn');

  const inMinutesDelta =
    inDate.getHours() * 60 + inDate.getMinutes() - (data.workStartHour * 60 + data.workStartMinute);

  const openTimeEditor = () => {
    const base = outDate ?? new Date(inDate.getFullYear(), inDate.getMonth(), inDate.getDate(), data.workEndHour, data.workEndMinute);
    setDraftTime(base);
    setPickingTime(true);
  };

  const applyCheckOutTime = async (picked: Date) => {
    const target = new Date(
      dayDate.getFullYear(),
      dayDate.getMonth(),
      dayDate.getDate(),
      picked.getHours(),
      picked.getMinutes(),
      0,
      0
    );
    try {
      await setCheckOutTime(target, dayKey);
    } catch (err) {
      Alert.alert('Không lưu được', err instanceof Error ? err.message : 'Giờ ra về phải sau giờ vào.');
    }
  };

  return (
    <Modal visible={Boolean(dayKey)} animationType="fade" presentationStyle="fullScreen" onRequestClose={onClose}>
      <SafeAreaView style={styles.root}>
        <View style={styles.topBar}>
          <View>
            <Text style={styles.dateTitle}>{DayText.longDate(dayDate)}</Text>
            <Text style={styles.subInfo}>
              Vào {DayText.clockFromDate(inDate)} ({arrivalText(inMinutesDelta)})
              {outDate ? ` · Ra ${DayText.clockFromDate(outDate)}` : ''}
              {worked !== null ? ` · ${DayText.duration(worked)}` : ''}
            </Text>
          </View>
          <Pressable onPress={onClose} style={styles.closeBtn} accessibilityRole="button" accessibilityLabel="Đóng">
            <Ionicons name="close" size={24} color="#FFFFFF" />
          </Pressable>
        </View>

        <View style={styles.cardArea}>
          <Pressable
            onPress={() => hasOutPhoto && setActiveKind((k) => (k === 'checkIn' ? 'checkOut' : 'checkIn'))}
            style={styles.photoCard}
          >
            {imgUri ? (
              <Image source={{ uri: imgUri }} style={StyleSheet.absoluteFill} resizeMode="cover" />
            ) : (
              <View style={[StyleSheet.absoluteFill, styles.missingPhoto]}>
                <Ionicons name="image-outline" size={42} color="rgba(255,255,255,0.45)" />
                <Text style={styles.missingText}>Ảnh đã được dọn</Text>
              </View>
            )}
            {vidUri ? <LoopingVideo uri={vidUri} /> : null}
            <LinearGradient
              colors={['transparent', 'rgba(0,0,0,0.65)']}
              style={styles.scrim}
              start={{ x: 0, y: 0 }}
              end={{ x: 0, y: 1 }}
            >
              <Text style={styles.cardBadge}>
                {showingOut
                  ? `Ra ${outDate ? DayText.clockFromDate(outDate) : ''}`
                  : `Vào ${DayText.clockFromDate(inDate)}`}
              </Text>
              {hasOutPhoto ? <Text style={styles.flipHint}>Chạm để lật ảnh Vào / Ra</Text> : null}
            </LinearGradient>
          </Pressable>
        </View>

        <View style={styles.bottomActions}>
          <Pressable onPress={openTimeEditor} style={styles.editTimeBtn}>
            <Ionicons name="time-outline" size={18} color="#FFFFFF" />
            <Text style={styles.editTimeText}>{outDate ? 'Sửa giờ ra về' : 'Thêm giờ ra về'}</Text>
          </Pressable>
        </View>

        {pickingTime ? (
          <View style={styles.pickerWrap}>
            <DateTimePicker
              value={draftTime}
              mode="time"
              is24Hour={true}
              display={Platform.OS === 'ios' ? 'spinner' : 'default'}
              onChange={(event, selected) => {
                if (Platform.OS === 'android') {
                  setPickingTime(false);
                }
                if (event.type === 'set' && selected) {
                  setDraftTime(selected);
                  if (Platform.OS === 'android') {
                    void applyCheckOutTime(selected);
                  }
                }
              }}
            />
            {Platform.OS === 'ios' ? (
              <View style={styles.iosPickerRow}>
                <Pressable onPress={() => setPickingTime(false)} style={styles.iosBtn}>
                  <Text style={styles.iosBtnText}>Huỷ</Text>
                </Pressable>
                <Pressable
                  onPress={() => {
                    setPickingTime(false);
                    void applyCheckOutTime(draftTime);
                  }}
                  style={[styles.iosBtn, styles.iosBtnPrimary]}
                >
                  <Text style={styles.iosBtnText}>Lưu giờ ra</Text>
                </Pressable>
              </View>
            ) : null}
          </View>
        ) : null}
      </SafeAreaView>
    </Modal>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: '#000000' },
  topBar: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    paddingHorizontal: 20,
    paddingTop: 12,
    paddingBottom: 8,
  },
  dateTitle: { color: '#FFFFFF', fontSize: 18, fontWeight: '700' },
  subInfo: { color: 'rgba(255,255,255,0.75)', fontSize: 13, marginTop: 2 },
  closeBtn: {
    width: 40,
    height: 40,
    borderRadius: 20,
    backgroundColor: 'rgba(255,255,255,0.14)',
    alignItems: 'center',
    justifyContent: 'center',
  },
  cardArea: { flex: 1, justifyContent: 'center', alignItems: 'center', padding: 20 },
  photoCard: {
    width: '100%',
    maxWidth: 340,
    aspectRatio: 0.7,
    borderRadius: 32,
    overflow: 'hidden',
    backgroundColor: '#1C1A2E',
  },
  missingPhoto: { alignItems: 'center', justifyContent: 'center', gap: 8 },
  missingText: { color: 'rgba(255,255,255,0.6)', fontSize: 13 },
  scrim: { position: 'absolute', left: 0, right: 0, bottom: 0, padding: 20, paddingTop: 48 },
  cardBadge: { color: '#FFFFFF', fontSize: 20, fontWeight: '700' },
  flipHint: { color: 'rgba(255,255,255,0.75)', fontSize: 12, marginTop: 4 },
  bottomActions: { alignItems: 'center', paddingBottom: 24 },
  editTimeBtn: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
    paddingHorizontal: 18,
    paddingVertical: 11,
    borderRadius: 24,
    backgroundColor: 'rgba(255,255,255,0.14)',
  },
  editTimeText: { color: '#FFFFFF', fontSize: 14, fontWeight: '600' },
  pickerWrap: { backgroundColor: '#1C1A2E', padding: 12, borderTopLeftRadius: 20, borderTopRightRadius: 20 },
  iosPickerRow: { flexDirection: 'row', justifyContent: 'flex-end', gap: 12, paddingTop: 8 },
  iosBtn: { paddingHorizontal: 16, paddingVertical: 8, borderRadius: 12 },
  iosBtnPrimary: { backgroundColor: '#F26B33' },
  iosBtnText: { color: '#FFFFFF', fontWeight: '600' },
});
