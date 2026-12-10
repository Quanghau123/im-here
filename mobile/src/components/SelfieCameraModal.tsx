import { Ionicons } from '@expo/vector-icons';
import { CameraView, useCameraPermissions } from 'expo-camera';
import React, { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, Modal, Pressable, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

export type CameraCaptureResult =
  | { type: 'photo'; uri: string; width?: number; height?: number }
  | { type: 'video'; uri: string };

interface SelfieCameraModalProps {
  visible: boolean;
  onCancel: () => void;
  onCaptured: (result: CameraCaptureResult) => void;
}

export function SelfieCameraModal({ visible, onCancel, onCaptured }: SelfieCameraModalProps) {
  const [permission, requestPermission] = useCameraPermissions();
  const [mode, setMode] = useState<'picture' | 'video'>('picture');
  const [recording, setRecording] = useState(false);
  const [busy, setBusy] = useState(false);
  const [errorText, setErrorText] = useState<string | null>(null);
  const cameraRef = useRef<CameraView>(null);

  useEffect(() => {
    if (visible && !permission?.granted) {
      void requestPermission();
    }
    if (!visible) {
      setRecording(false);
      setBusy(false);
      setErrorText(null);
    }
  }, [visible, permission?.granted, requestPermission]);

  const handleCapture = async () => {
    if (!cameraRef.current || busy) return;
    setErrorText(null);

    if (mode === 'picture') {
      setBusy(true);
      try {
        const photo = await cameraRef.current.takePictureAsync({ quality: 0.9 });
        if (photo?.uri) {
          onCaptured({ type: 'photo', uri: photo.uri, width: photo.width, height: photo.height });
        }
      } catch {
        setErrorText('Không chụp được ảnh. Hãy thử lại.');
      } finally {
        setBusy(false);
      }
      return;
    }

    if (recording) {
      cameraRef.current.stopRecording();
      return;
    }

    setRecording(true);
    try {
      const video = await cameraRef.current.recordAsync({ maxDuration: 3 });
      if (video?.uri) {
        onCaptured({ type: 'video', uri: video.uri });
      }
    } catch {
      setErrorText('Không quay được video. Hãy thử lại.');
    } finally {
      setRecording(false);
    }
  };

  return (
    <Modal visible={visible} animationType="slide" presentationStyle="fullScreen" onRequestClose={onCancel}>
      <SafeAreaView style={styles.root}>
        <View style={styles.header}>
          <Pressable onPress={onCancel} style={styles.closeBtn} accessibilityRole="button" accessibilityLabel="Đóng camera">
            <Ionicons name="close" size={26} color="#FFFFFF" />
          </Pressable>
          <View style={styles.modeSwitch}>
            <Pressable
              onPress={() => !recording && setMode('picture')}
              style={[styles.modePill, mode === 'picture' && styles.modePillActive]}
            >
              <Text style={[styles.modeText, mode === 'picture' && styles.modeTextActive]}>Ảnh</Text>
            </Pressable>
            <Pressable
              onPress={() => !recording && setMode('video')}
              style={[styles.modePill, mode === 'video' && styles.modePillActive]}
            >
              <Text style={[styles.modeText, mode === 'video' && styles.modeTextActive]}>Video 3s</Text>
            </Pressable>
          </View>
          <View style={styles.closeBtn} />
        </View>

        {!permission ? (
          <View style={styles.center}>
            <ActivityIndicator color="#FFFFFF" />
          </View>
        ) : !permission.granted ? (
          <View style={styles.center}>
            <Text style={styles.permTitle}>Cần quyền Camera để chụp selfie</Text>
            <Pressable onPress={() => void requestPermission()} style={styles.permBtn}>
              <Text style={styles.permBtnText}>Cấp quyền Camera</Text>
            </Pressable>
          </View>
        ) : (
          <View style={styles.cameraWrap}>
            <CameraView
              ref={cameraRef}
              style={styles.camera}
              facing="front"
              mode={mode}
              mute={true}
            />
          </View>
        )}

        {errorText ? <Text style={styles.error}>{errorText}</Text> : null}

        <View style={styles.footer}>
          <Pressable
            onPress={() => void handleCapture()}
            disabled={!permission?.granted || busy}
            style={[styles.shutterOuter, recording && styles.shutterRecording]}
            accessibilityRole="button"
            accessibilityLabel={mode === 'picture' ? 'Chụp ảnh' : recording ? 'Dừng quay' : 'Quay video 3 giây'}
          >
            <View style={[styles.shutterInner, mode === 'video' && styles.shutterVideo, recording && styles.shutterSquare]} />
          </Pressable>
        </View>
      </SafeAreaView>
    </Modal>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: '#000000' },
  header: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 16,
    paddingVertical: 10,
  },
  closeBtn: { width: 44, height: 44, alignItems: 'center', justifyContent: 'center' },
  modeSwitch: {
    flexDirection: 'row',
    backgroundColor: 'rgba(255,255,255,0.12)',
    borderRadius: 20,
    padding: 3,
    gap: 4,
  },
  modePill: { paddingHorizontal: 14, paddingVertical: 6, borderRadius: 16 },
  modePillActive: { backgroundColor: '#FFFFFF' },
  modeText: { color: '#FFFFFF', fontSize: 13, fontWeight: '600' },
  modeTextActive: { color: '#1C1A2E' },
  cameraWrap: { flex: 1, marginHorizontal: 16, borderRadius: 28, overflow: 'hidden', backgroundColor: '#111111' },
  camera: { flex: 1 },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center', padding: 24, gap: 16 },
  permTitle: { color: '#FFFFFF', fontSize: 16, textAlign: 'center' },
  permBtn: { backgroundColor: '#F26B33', paddingHorizontal: 20, paddingVertical: 12, borderRadius: 24 },
  permBtnText: { color: '#FFFFFF', fontWeight: '700', fontSize: 15 },
  error: { color: '#FF8A80', textAlign: 'center', marginTop: 8, fontSize: 13 },
  footer: { height: 112, alignItems: 'center', justifyContent: 'center' },
  shutterOuter: {
    width: 76,
    height: 76,
    borderRadius: 38,
    borderWidth: 4,
    borderColor: '#FFFFFF',
    alignItems: 'center',
    justifyContent: 'center',
  },
  shutterRecording: { borderColor: '#F26B33' },
  shutterInner: { width: 60, height: 60, borderRadius: 30, backgroundColor: '#FFFFFF' },
  shutterVideo: { backgroundColor: '#F26B33' },
  shutterSquare: { width: 28, height: 28, borderRadius: 6 },
});
