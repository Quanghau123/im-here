import { Ionicons } from '@expo/vector-icons';
import { StatusBar } from 'expo-status-bar';
import React, { useEffect, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context';
import { SkyBackground } from './src/components/SkyBackground.tsx';
import { currentSky, skyTokens } from './src/core/sky.ts';
import { FriendsScreen } from './src/screens/FriendsScreen.tsx';
import { HistoryScreen } from './src/screens/HistoryScreen.tsx';
import { SettingsScreen } from './src/screens/SettingsScreen.tsx';
import { TodayScreen } from './src/screens/TodayScreen.tsx';
import { AttendanceProvider, useAttendance } from './src/services/attendanceStore.tsx';
import { SocialProvider } from './src/services/socialService.tsx';

type TabKey = 'today' | 'friends' | 'history' | 'settings';

function MainShell() {
  const { skyMode, currentStreak } = useAttendance();
  const [tab, setTab] = useState<TabKey>('today');
  const [now, setNow] = useState(() => new Date());

  useEffect(() => {
    const id = setInterval(() => setNow(new Date()), 30_000);
    return () => clearInterval(id);
  }, []);

  const sky = currentSky(skyMode, now);
  const tokens = skyTokens(sky);
  const streakCount = currentStreak(now);

  return (
    <View style={styles.root}>
      <StatusBar style={sky === 'night' ? 'light' : 'dark'} />
      <SkyBackground mode={skyMode} now={now} streakCount={streakCount} />
      <SafeAreaView style={styles.safeArea} edges={['top', 'bottom']}>
        <View style={styles.screenWrap}>
          {tab === 'today' ? <TodayScreen now={now} /> : null}
          {tab === 'friends' ? <FriendsScreen now={now} /> : null}
          {tab === 'history' ? <HistoryScreen now={now} /> : null}
          {tab === 'settings' ? <SettingsScreen now={now} /> : null}
        </View>

        <View style={[styles.tabBar, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}>
          <TabButton
            label="Hôm nay"
            icon={tab === 'today' ? 'sunny' : 'sunny-outline'}
            active={tab === 'today'}
            tokens={tokens}
            onPress={() => setTab('today')}
          />
          <TabButton
            label="Bạn bè"
            icon={tab === 'friends' ? 'people' : 'people-outline'}
            active={tab === 'friends'}
            tokens={tokens}
            onPress={() => setTab('friends')}
          />
          <TabButton
            label="Lịch sử"
            icon={tab === 'history' ? 'calendar' : 'calendar-outline'}
            active={tab === 'history'}
            tokens={tokens}
            onPress={() => setTab('history')}
          />
          <TabButton
            label="Cài đặt"
            icon={tab === 'settings' ? 'settings' : 'settings-outline'}
            active={tab === 'settings'}
            tokens={tokens}
            onPress={() => setTab('settings')}
          />
        </View>
      </SafeAreaView>
    </View>
  );
}

function TabButton({
  label,
  icon,
  active,
  tokens,
  onPress,
}: {
  label: string;
  icon: keyof typeof Ionicons.glyphMap;
  active: boolean;
  tokens: ReturnType<typeof skyTokens>;
  onPress: () => void;
}) {
  return (
    <Pressable onPress={onPress} style={styles.tabBtn} accessibilityRole="tab" accessibilityState={{ selected: active }}>
      <Ionicons name={icon} size={22} color={active ? tokens.accent : tokens.inkSecondary} />
      <Text style={[styles.tabLabel, { color: active ? tokens.accentText : tokens.inkSecondary }]}>{label}</Text>
    </Pressable>
  );
}

export default function App() {
  return (
    <SafeAreaProvider>
      <AttendanceProvider>
        <SocialProvider>
          <MainShell />
        </SocialProvider>
      </AttendanceProvider>
    </SafeAreaProvider>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1 },
  safeArea: { flex: 1 },
  screenWrap: { flex: 1 },
  tabBar: {
    flexDirection: 'row',
    marginHorizontal: 20,
    marginBottom: 8,
    borderRadius: 28,
    borderWidth: 1,
    paddingVertical: 8,
    paddingHorizontal: 12,
  },
  tabBtn: { flex: 1, alignItems: 'center', justifyContent: 'center', gap: 2, minHeight: 44 },
  tabLabel: { fontSize: 11, fontWeight: '600' },
});
