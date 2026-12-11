import { Ionicons } from '@expo/vector-icons';
import DateTimePicker from '@react-native-community/datetimepicker';
import * as Haptics from 'expo-haptics';
import { LinearGradient } from 'expo-linear-gradient';
import { useVideoPlayer, VideoView } from 'expo-video';
import React, { useMemo, useRef, useState } from 'react';
import {
  ActivityIndicator,
  Alert,
  Dimensions,
  FlatList,
  Image,
  Modal,
  Platform,
  Pressable,
  RefreshControl,
  ScrollView,
  StyleSheet,
  Switch,
  Text,
  TextInput,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import * as DayText from '../core/dayText.ts';
import {
  computeFriendsAttendanceStats,
  formatVietnameseDayBanner,
  groupMomentsByDay,
  type FriendStatsPerson,
} from '../core/friendsStats.ts';
import { currentSky, skyTokens } from '../core/sky.ts';
import { addDays, startOfDay } from '../core/types.ts';
import { useAttendance } from '../services/attendanceStore.tsx';
import { type MomentItem, useSocial } from '../services/socialService.tsx';

const REACTIONS = ['❤️', '🔥', '😂', '🥹', '👍'];
const { width: SCREEN_W, height: SCREEN_H } = Dimensions.get('window');

function MomentVideo({ uri, active }: { uri: string; active: boolean }) {
  const player = useVideoPlayer(uri, (p) => {
    p.loop = true;
    p.muted = true;
    if (active) p.play();
  });

  React.useEffect(() => {
    if (active) {
      player.play();
    } else {
      player.pause();
    }
  }, [active, player]);

  return <VideoView player={player} style={StyleSheet.absoluteFill} contentFit="cover" nativeControls={false} />;
}

export function FriendsScreen({ now }: { now: Date }) {
  const { skyMode } = useAttendance();
  const sky = currentSky(skyMode, now);
  const tokens = skyTokens(sky);

  const {
    configured,
    loading,
    session,
    profile,
    friends,
    incomingRequests,
    outgoingRequests,
    moments,
    signIn,
    signUp,
    signOut,
    refreshAll,
    sendFriendRequest,
    acceptFriendRequest,
    removeFriendship,
    toggleReaction,
  } = useSocial();

  const [isRegister, setIsRegister] = useState(false);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [username, setUsername] = useState('');
  const [displayName, setDisplayName] = useState('');
  const [authBusy, setAuthBusy] = useState(false);

  const [filterUserId, setFilterUserId] = useState<string | null>(null);
  const [dropdownOpen, setDropdownOpen] = useState(false);
  const [friendsModalOpen, setFriendsModalOpen] = useState(false);
  const [statsModalOpen, setStatsModalOpen] = useState(false);
  const [friendUsernameInput, setFriendUsernameInput] = useState('');
  const [refreshing, setRefreshing] = useState(false);

  const [statsStartDate, setStatsStartDate] = useState(() => addDays(startOfDay(now), -6));
  const [statsEndDate, setStatsEndDate] = useState(() => startOfDay(now));
  const [statsWorkdaysOnly, setStatsWorkdaysOnly] = useState(true);
  const [pickingStatsDate, setPickingStatsDate] = useState<'start' | 'end' | null>(null);

  const [viewerIndex, setViewerIndex] = useState<number | null>(null);
  const viewerListRef = useRef<FlatList<MomentItem>>(null);

  const filteredMoments = useMemo(() => {
    if (!filterUserId) return moments;
    return moments.filter((m) => m.sender_id === filterUserId);
  }, [filterUserId, moments]);

  const dayGroups = useMemo(() => groupMomentsByDay(filteredMoments), [filteredMoments]);

  const momentIndexById = useMemo(() => {
    const map = new Map<string, number>();
    filteredMoments.forEach((m, idx) => map.set(m.id, idx));
    return map;
  }, [filteredMoments]);

  const statsPeople = useMemo<FriendStatsPerson[]>(() => {
    const list: FriendStatsPerson[] = [];
    if (profile) {
      list.push({ id: profile.id, displayName: `${profile.display_name} (Bạn)`, username: profile.username });
    }
    for (const f of friends) {
      list.push({
        id: f.otherProfile.id,
        displayName: f.otherProfile.display_name,
        username: f.otherProfile.username,
      });
    }
    if (filterUserId) {
      return list.filter((p) => p.id === filterUserId);
    }
    return list;
  }, [filterUserId, friends, profile]);

  const attendanceStats = useMemo(
    () =>
      computeFriendsAttendanceStats(
        statsPeople,
        moments,
        statsStartDate,
        statsEndDate,
        statsWorkdaysOnly
      ),
    [moments, statsEndDate, statsPeople, statsStartDate, statsWorkdaysOnly]
  );

  const selectedFriendLabel = useMemo(() => {
    if (!filterUserId) return `Tất cả bạn bè (${friends.length})`;
    const found = friends.find((f) => f.otherProfile.id === filterUserId);
    return found ? found.otherProfile.display_name : `Tất cả bạn bè (${friends.length})`;
  }, [filterUserId, friends]);

  const handleAuth = async () => {
    if (authBusy) return;
    setAuthBusy(true);
    try {
      if (isRegister) {
        await signUp(email, password, username, displayName);
      } else {
        await signIn(email, password);
      }
    } catch (err) {
      Alert.alert('Không thực hiện được', err instanceof Error ? err.message : 'Kiểm tra lại thông tin.');
    } finally {
      setAuthBusy(false);
    }
  };

  const handleSendFriend = async () => {
    try {
      await sendFriendRequest(friendUsernameInput);
      setFriendUsernameInput('');
      void Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
      Alert.alert('Đã gửi lời mời', 'Chờ bạn bè chấp nhận nhé.');
    } catch (err) {
      Alert.alert('Không gửi được', err instanceof Error ? err.message : 'Thử lại sau.');
    }
  };

  if (!configured) {
    return (
      <View style={[styles.centerWrap, { paddingHorizontal: 24 }]}>
        <View style={[styles.glassCard, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}>
          <Ionicons name="cloud-offline-outline" size={36} color={tokens.accent} />
          <Text style={[styles.cardHeading, { color: tokens.ink }]}>Chưa kết nối Supabase</Text>
          <Text style={[styles.cardSub, { color: tokens.inkSecondary }]}>
            Kiểm tra lại EXPO_PUBLIC_SUPABASE_URL và EXPO_PUBLIC_SUPABASE_ANON_KEY khi build app.
          </Text>
        </View>
      </View>
    );
  }

  if (loading) {
    return (
      <View style={styles.centerWrap}>
        <ActivityIndicator color={tokens.accent} size="large" />
      </View>
    );
  }

  if (!session) {
    return (
      <ScrollView contentContainerStyle={styles.authContainer} keyboardShouldPersistTaps="handled">
        <View style={[styles.glassCard, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}>
          <Text style={[styles.authTitle, { color: tokens.ink }]}>
            {isRegister ? 'Tạo tài khoản Bạn bè' : 'Đăng nhập Bạn bè'}
          </Text>
          <Text style={[styles.cardSub, { color: tokens.inkSecondary }]}>
            Khi chụp có mặt ở tab Hôm nay, ảnh sẽ tự động gửi tới bạn bè của bạn.
          </Text>

          {isRegister ? (
            <>
              <TextInput
                value={displayName}
                onChangeText={setDisplayName}
                placeholder="Tên hiển thị (VD: Quang Hậu)"
                placeholderTextColor={tokens.inkSecondary}
                style={[styles.input, { color: tokens.ink, backgroundColor: tokens.surface, borderColor: tokens.glassBorder }]}
              />
              <TextInput
                value={username}
                onChangeText={setUsername}
                autoCapitalize="none"
                placeholder="Username (vd: quanghau)"
                placeholderTextColor={tokens.inkSecondary}
                style={[styles.input, { color: tokens.ink, backgroundColor: tokens.surface, borderColor: tokens.glassBorder }]}
              />
            </>
          ) : null}

          <TextInput
            value={email}
            onChangeText={setEmail}
            autoCapitalize="none"
            keyboardType="email-address"
            placeholder="Email"
            placeholderTextColor={tokens.inkSecondary}
            style={[styles.input, { color: tokens.ink, backgroundColor: tokens.surface, borderColor: tokens.glassBorder }]}
          />
          <TextInput
            value={password}
            onChangeText={setPassword}
            secureTextEntry
            placeholder="Mật khẩu (tối thiểu 6 ký tự)"
            placeholderTextColor={tokens.inkSecondary}
            style={[styles.input, { color: tokens.ink, backgroundColor: tokens.surface, borderColor: tokens.glassBorder }]}
          />

          <Pressable onPress={() => void handleAuth()} disabled={authBusy} style={[styles.primaryBtn, { backgroundColor: tokens.accent }]}>
            <Text style={styles.primaryBtnText}>
              {authBusy ? 'Đang xử lý...' : isRegister ? 'Đăng ký' : 'Đăng nhập'}
            </Text>
          </Pressable>

          <Pressable onPress={() => setIsRegister((v) => !v)} style={styles.switchBtn}>
            <Text style={[styles.switchBtnText, { color: tokens.ink }]}>
              {isRegister ? 'Đã có tài khoản? Đăng nhập' : 'Chưa có tài khoản? Đăng ký ngay'}
            </Text>
          </Pressable>
        </View>
      </ScrollView>
    );
  }

  return (
    <View style={styles.root}>
      {/* Header */}
      <View style={styles.headerRow}>
        <View style={styles.headerLeft}>
          <Text style={[styles.title, { color: tokens.ink }]} numberOfLines={1}>
            Bạn bè
          </Text>
          <Text style={[styles.subHandle, { color: tokens.inkSecondary }]} numberOfLines={1}>
            @{profile?.username ?? 'user'} · {friends.length} bạn
          </Text>
        </View>
        <View style={styles.headerActions}>
          <Pressable
            onPress={() => setStatsModalOpen(true)}
            style={[styles.iconPill, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}
          >
            <Ionicons name="stats-chart-outline" size={15} color={tokens.ink} />
            <Text style={[styles.iconPillText, { color: tokens.ink }]}>Thống kê</Text>
          </Pressable>
          <Pressable
            onPress={() => setFriendsModalOpen(true)}
            style={[styles.iconPill, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}
          >
            <Ionicons name="person-add-outline" size={15} color={tokens.ink} />
            <Text style={[styles.iconPillText, { color: tokens.ink }]}>
              Kết bạn{incomingRequests.length > 0 ? ` (${incomingRequests.length})` : ''}
            </Text>
          </Pressable>
          <Pressable
            onPress={() => void signOut()}
            style={[styles.iconBtn, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}
            accessibilityLabel="Đăng xuất"
          >
            <Ionicons name="log-out-outline" size={18} color={tokens.ink} />
          </Pressable>
        </View>
      </View>

      {/* Collapsible Friend Dropdown */}
      <View style={styles.dropdownSection}>
        <Pressable
          onPress={() => setDropdownOpen((v) => !v)}
          style={[styles.dropdownTrigger, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}
        >
          <View style={styles.dropdownTriggerLeft}>
            <Ionicons name="people-outline" size={16} color={tokens.accent} />
            <Text style={[styles.dropdownTriggerText, { color: tokens.ink }]} numberOfLines={1}>
              {selectedFriendLabel}
            </Text>
          </View>
          <Ionicons name={dropdownOpen ? 'chevron-up' : 'chevron-down'} size={18} color={tokens.inkSecondary} />
        </Pressable>

        {dropdownOpen ? (
          <View
            style={[
              styles.dropdownPanel,
              {
                backgroundColor: tokens.isDark ? 'rgba(22, 26, 64, 0.94)' : 'rgba(255, 255, 255, 0.92)',
                borderColor: tokens.glassBorder,
                maxHeight: SCREEN_H * 0.34,
              },
            ]}
          >
            <ScrollView nestedScrollEnabled showsVerticalScrollIndicator={true}>
              <Pressable
                onPress={() => {
                  setFilterUserId(null);
                  setDropdownOpen(false);
                }}
                style={[styles.dropdownItem, filterUserId === null && { backgroundColor: tokens.accentRingFill }]}
              >
                <Text style={[styles.dropdownItemText, { color: tokens.ink }]}>Tất cả bạn bè ({friends.length})</Text>
                {filterUserId === null ? <Ionicons name="checkmark" size={17} color={tokens.accent} /> : null}
              </Pressable>

              {friends.map((f) => {
                const active = filterUserId === f.otherProfile.id;
                return (
                  <Pressable
                    key={f.id}
                    onPress={() => {
                      setFilterUserId(f.otherProfile.id);
                      setDropdownOpen(false);
                    }}
                    style={[styles.dropdownItem, active && { backgroundColor: tokens.accentRingFill }]}
                  >
                    <View style={{ flex: 1 }}>
                      <Text style={[styles.dropdownItemText, { color: tokens.ink }]} numberOfLines={1}>
                        {f.otherProfile.display_name}
                      </Text>
                      <Text style={[styles.dropdownItemSub, { color: tokens.inkSecondary }]} numberOfLines={1}>
                        @{f.otherProfile.username}
                      </Text>
                    </View>
                    {active ? <Ionicons name="checkmark" size={17} color={tokens.accent} /> : null}
                  </Pressable>
                );
              })}
            </ScrollView>
          </View>
        ) : null}
      </View>

      {/* Day-Grouped 3-Column Photo Cards */}
      <ScrollView
        style={styles.gridList}
        contentContainerStyle={styles.dayGroupsContent}
        showsVerticalScrollIndicator={false}
        refreshControl={
          <RefreshControl
            refreshing={refreshing}
            onRefresh={() => {
              setRefreshing(true);
              void refreshAll().finally(() => setRefreshing(false));
            }}
          />
        }
      >
        {dayGroups.length === 0 ? (
          <View style={[styles.emptyCard, { backgroundColor: tokens.softCardSurface, borderColor: tokens.softCardBorder }]}>
            <Ionicons name="camera-outline" size={32} color={tokens.inkSecondary} />
            <Text style={[styles.emptyText, { color: tokens.inkSecondary }]}>
              Chưa có ảnh nào. Chụp ở tab Hôm nay để tự động chia sẻ với bạn bè!
            </Text>
          </View>
        ) : (
          dayGroups.map((group) => (
            <View
              key={group.dayKey}
              style={[styles.dayCard, { backgroundColor: tokens.softCardSurface, borderColor: tokens.softCardBorder }]}
            >
              <View style={styles.dayCardHeader}>
                <Text style={[styles.dayCardTitle, { color: tokens.ink }]}>{group.title}</Text>
                <Text style={[styles.dayCardCount, { color: tokens.inkSecondary }]}>{group.items.length} ảnh</Text>
              </View>

              <View style={styles.dayGrid}>
                {group.items.map((item) => {
                  const isMe = item.sender_id === session.user.id;
                  const senderLabel = isMe ? 'Bạn' : item.sender?.display_name ?? 'Bạn bè';
                  const flatIndex = momentIndexById.get(item.id) ?? 0;

                  return (
                    <Pressable
                      key={item.id}
                      onPress={() => setViewerIndex(flatIndex)}
                      style={styles.gridCellSlot}
                      accessibilityRole="button"
                      accessibilityLabel={`Ảnh từ ${senderLabel}`}
                    >
                      <View style={[styles.gridCard, { backgroundColor: tokens.viewfinderBg }]}>
                        {item.media_type === 'photo' ? (
                          <Image source={{ uri: item.media_url }} style={StyleSheet.absoluteFill} resizeMode="cover" />
                        ) : (
                          <View style={styles.videoGridPlaceholder}>
                            <Ionicons name="videocam" size={26} color="rgba(255,255,255,0.85)" />
                          </View>
                        )}

                        {item.media_type === 'video' ? (
                          <View style={styles.videoBadge}>
                            <Ionicons name="play" size={10} color="#FFFFFF" />
                          </View>
                        ) : null}

                        <LinearGradient
                          colors={['transparent', 'rgba(0,0,0,0.72)']}
                          style={styles.gridScrim}
                          start={{ x: 0, y: 0 }}
                          end={{ x: 0, y: 1 }}
                        >
                          <Text style={styles.gridSender} numberOfLines={1}>
                            {senderLabel}
                          </Text>
                          <Text style={styles.gridTime}>{DayText.clockFromDate(new Date(item.created_at))}</Text>
                        </LinearGradient>
                      </View>
                    </Pressable>
                  );
                })}
              </View>
            </View>
          ))
        )}
      </ScrollView>

      {/* Zoomed Horizontal Swipe Viewer */}
      <Modal
        visible={viewerIndex !== null}
        animationType="fade"
        presentationStyle="fullScreen"
        onRequestClose={() => setViewerIndex(null)}
      >
        <SafeAreaView style={styles.viewerRoot}>
          <View style={styles.viewerHeader}>
            <Text style={styles.viewerCounter}>
              {viewerIndex !== null ? `${viewerIndex + 1} / ${filteredMoments.length}` : ''}
            </Text>
            <Pressable
              onPress={() => setViewerIndex(null)}
              style={styles.viewerCloseBtn}
              accessibilityRole="button"
              accessibilityLabel="Đóng xem ảnh"
            >
              <Ionicons name="close" size={24} color="#FFFFFF" />
            </Pressable>
          </View>

          {viewerIndex !== null ? (
            <FlatList
              ref={viewerListRef}
              data={filteredMoments}
              keyExtractor={(item) => item.id}
              horizontal
              pagingEnabled
              showsHorizontalScrollIndicator={false}
              initialScrollIndex={viewerIndex}
              getItemLayout={(_, index) => ({
                length: SCREEN_W,
                offset: SCREEN_W * index,
                index,
              })}
              onMomentumScrollEnd={(e) => {
                const nextIdx = Math.round(e.nativeEvent.contentOffset.x / SCREEN_W);
                if (nextIdx >= 0 && nextIdx < filteredMoments.length) {
                  setViewerIndex(nextIdx);
                }
              }}
              renderItem={({ item, index }) => (
                <ZoomedMomentPage
                  item={item}
                  active={viewerIndex === index}
                  currentUserId={session.user.id}
                  onReact={(emoji) => void toggleReaction(item.id, emoji)}
                />
              )}
            />
          ) : null}
        </SafeAreaView>
      </Modal>

      {/* Friends Attendance Statistics Modal */}
      <Modal visible={statsModalOpen} animationType="slide" presentationStyle="pageSheet" onRequestClose={() => setStatsModalOpen(false)}>
        <SafeAreaView style={[styles.modalRoot, { backgroundColor: tokens.isDark ? '#161A40' : '#F5F0E8' }]}>
          <View style={styles.modalHeader}>
            <Text style={[styles.modalTitle, { color: tokens.ink }]}>Thống kê chấm công</Text>
            <Pressable onPress={() => setStatsModalOpen(false)} style={styles.iconBtn}>
              <Ionicons name="close" size={22} color={tokens.ink} />
            </Pressable>
          </View>

          <ScrollView contentContainerStyle={styles.modalContent}>
            <View style={[styles.statsFilterCard, { backgroundColor: tokens.surface }]}>
              <View style={styles.dateRow}>
                <Pressable
                  onPress={() => setPickingStatsDate('start')}
                  style={[styles.dateBox, { backgroundColor: tokens.softCardSurface, borderColor: tokens.glassBorder }]}
                >
                  <Text style={[styles.dateBoxLabel, { color: tokens.inkSecondary }]}>Từ ngày</Text>
                  <Text style={[styles.dateBoxValue, { color: tokens.ink }]}>
                    {formatVietnameseDayBanner(statsStartDate).replace('Ngày ', '')}
                  </Text>
                </Pressable>
                <Pressable
                  onPress={() => setPickingStatsDate('end')}
                  style={[styles.dateBox, { backgroundColor: tokens.softCardSurface, borderColor: tokens.glassBorder }]}
                >
                  <Text style={[styles.dateBoxLabel, { color: tokens.inkSecondary }]}>Đến ngày</Text>
                  <Text style={[styles.dateBoxValue, { color: tokens.ink }]}>
                    {formatVietnameseDayBanner(statsEndDate).replace('Ngày ', '')}
                  </Text>
                </Pressable>
              </View>

              <View style={styles.workdaysToggleRow}>
                <Text style={[styles.workdaysToggleText, { color: tokens.ink }]}>Chỉ tính ngày làm việc (T2–T6)</Text>
                <Switch
                  value={statsWorkdaysOnly}
                  onValueChange={setStatsWorkdaysOnly}
                  trackColor={{ true: tokens.accent }}
                />
              </View>
            </View>

            {attendanceStats.length === 0 ? (
              <Text style={[styles.emptySmall, { color: tokens.inkSecondary }]}>
                Chọn ngày kết thúc lớn hơn hoặc bằng ngày bắt đầu.
              </Text>
            ) : (
              attendanceStats.map((st) => {
                const allGood =
                  st.missingAllDays.length === 0 &&
                  st.missingCheckInDays.length === 0 &&
                  st.missingCheckOutDays.length === 0;
                return (
                  <View key={st.person.id} style={[styles.statPersonCard, { backgroundColor: tokens.surface }]}>
                    <View style={styles.statPersonTop}>
                      <View style={{ flex: 1 }}>
                        <Text style={[styles.friendName, { color: tokens.ink }]}>{st.person.displayName}</Text>
                        <Text style={[styles.friendHandle, { color: tokens.inkSecondary }]}>@{st.person.username}</Text>
                      </View>
                      <View style={[styles.statBadge, { backgroundColor: allGood ? 'rgba(64,168,112,0.2)' : tokens.accentRingFill }]}>
                        <Text style={[styles.statBadgeText, { color: allGood ? '#2D8A57' : tokens.accentText }]}>
                          Đủ {st.completeDays}/{st.totalDays} ngày
                        </Text>
                      </View>
                    </View>

                    {allGood ? (
                      <Text style={styles.statOkText}>Đầy đủ chấm công vào và ra trong khoảng ngày này.</Text>
                    ) : (
                      <View style={styles.statIssues}>
                        {st.missingAllDays.length > 0 ? (
                          <Text style={styles.statWarnRed}>
                            • Chưa chấm công ({st.missingAllDays.length} ngày): {st.missingAllDays.join(', ')}
                          </Text>
                        ) : null}
                        {st.missingCheckInDays.length > 0 ? (
                          <Text style={styles.statWarnAmber}>
                            • Thiếu chấm công vào ({st.missingCheckInDays.length} ngày): {st.missingCheckInDays.join(', ')}
                          </Text>
                        ) : null}
                        {st.missingCheckOutDays.length > 0 ? (
                          <Text style={styles.statWarnOrange}>
                            • Quên chấm công ra ({st.missingCheckOutDays.length} ngày): {st.missingCheckOutDays.join(', ')}
                          </Text>
                        ) : null}
                      </View>
                    )}
                  </View>
                );
              })
            )}
          </ScrollView>

          {pickingStatsDate ? (
            <DateTimePicker
              value={pickingStatsDate === 'start' ? statsStartDate : statsEndDate}
              mode="date"
              maximumDate={now}
              display={Platform.OS === 'ios' ? 'spinner' : 'default'}
              onChange={(event, selected) => {
                if (Platform.OS === 'android') setPickingStatsDate(null);
                if (event.type === 'set' && selected) {
                  const picked = startOfDay(selected);
                  if (pickingStatsDate === 'start') {
                    setStatsStartDate(picked);
                    if (picked.getTime() > statsEndDate.getTime()) setStatsEndDate(picked);
                  } else {
                    setStatsEndDate(picked);
                    if (picked.getTime() < statsStartDate.getTime()) setStatsStartDate(picked);
                  }
                }
              }}
            />
          ) : null}
        </SafeAreaView>
      </Modal>

      {/* Friends Management Modal */}
      <Modal visible={friendsModalOpen} animationType="slide" presentationStyle="pageSheet" onRequestClose={() => setFriendsModalOpen(false)}>
        <SafeAreaView style={[styles.modalRoot, { backgroundColor: tokens.isDark ? '#161A40' : '#F5F0E8' }]}>
          <View style={styles.modalHeader}>
            <Text style={[styles.modalTitle, { color: tokens.ink }]}>Quản lý bạn bè</Text>
            <Pressable onPress={() => setFriendsModalOpen(false)} style={styles.iconBtn}>
              <Ionicons name="close" size={22} color={tokens.ink} />
            </Pressable>
          </View>

          <ScrollView contentContainerStyle={styles.modalContent}>
            <View style={styles.addRow}>
              <TextInput
                value={friendUsernameInput}
                onChangeText={setFriendUsernameInput}
                autoCapitalize="none"
                placeholder="Nhập username bạn bè..."
                placeholderTextColor={tokens.inkSecondary}
                style={[styles.addInput, { color: tokens.ink, backgroundColor: tokens.surface }]}
              />
              <Pressable onPress={() => void handleSendFriend()} style={[styles.addBtn, { backgroundColor: tokens.accent }]}>
                <Text style={styles.addBtnText}>Thêm</Text>
              </Pressable>
            </View>

            {incomingRequests.length > 0 ? (
              <View style={styles.sectionBlock}>
                <Text style={[styles.sectionLabel, { color: tokens.inkSecondary }]}>LỜI MỜI ĐẾN</Text>
                {incomingRequests.map((req) => (
                  <View key={req.id} style={[styles.friendRow, { backgroundColor: tokens.surface }]}>
                    <View style={{ flex: 1, paddingRight: 8 }}>
                      <Text style={[styles.friendName, { color: tokens.ink }]}>{req.otherProfile.display_name}</Text>
                      <Text style={[styles.friendHandle, { color: tokens.inkSecondary }]}>@{req.otherProfile.username}</Text>
                    </View>
                    <View style={styles.friendActions}>
                      <Pressable
                        onPress={() => void acceptFriendRequest(req.id)}
                        style={[styles.smallBtn, { backgroundColor: tokens.accent }]}
                      >
                        <Text style={styles.smallBtnText}>Chấp nhận</Text>
                      </Pressable>
                      <Pressable
                        onPress={() => void removeFriendship(req.id)}
                        style={[styles.smallBtn, { backgroundColor: tokens.track }]}
                      >
                        <Text style={[styles.smallBtnTextDark, { color: tokens.ink }]}>Từ chối</Text>
                      </Pressable>
                    </View>
                  </View>
                ))}
              </View>
            ) : null}

            {outgoingRequests.length > 0 ? (
              <View style={styles.sectionBlock}>
                <Text style={[styles.sectionLabel, { color: tokens.inkSecondary }]}>ĐÃ GỬI LỜI MỜI</Text>
                {outgoingRequests.map((req) => (
                  <View key={req.id} style={[styles.friendRow, { backgroundColor: tokens.surface }]}>
                    <View style={{ flex: 1 }}>
                      <Text style={[styles.friendName, { color: tokens.ink }]}>{req.otherProfile.display_name}</Text>
                      <Text style={[styles.friendHandle, { color: tokens.inkSecondary }]}>@{req.otherProfile.username}</Text>
                    </View>
                    <Pressable
                      onPress={() => void removeFriendship(req.id)}
                      style={[styles.smallBtn, { backgroundColor: tokens.track }]}
                    >
                      <Text style={[styles.smallBtnTextDark, { color: tokens.ink }]}>Huỷ</Text>
                    </Pressable>
                  </View>
                ))}
              </View>
            ) : null}

            <View style={styles.sectionBlock}>
              <Text style={[styles.sectionLabel, { color: tokens.inkSecondary }]}>BẠN BÈ ({friends.length})</Text>
              {friends.length === 0 ? (
                <Text style={[styles.emptySmall, { color: tokens.inkSecondary }]}>Chưa có bạn bè nào.</Text>
              ) : (
                friends.map((f) => (
                  <View key={f.id} style={[styles.friendRow, { backgroundColor: tokens.surface }]}>
                    <View style={{ flex: 1 }}>
                      <Text style={[styles.friendName, { color: tokens.ink }]}>{f.otherProfile.display_name}</Text>
                      <Text style={[styles.friendHandle, { color: tokens.inkSecondary }]}>@{f.otherProfile.username}</Text>
                    </View>
                    <Pressable
                      onPress={() => void removeFriendship(f.id)}
                      style={[styles.smallBtn, { backgroundColor: tokens.track }]}
                    >
                      <Text style={[styles.smallBtnTextDark, { color: tokens.ink }]}>Xoá</Text>
                    </Pressable>
                  </View>
                ))
              )}
            </View>

            <View style={[styles.widgetHintBox, { backgroundColor: tokens.surface }]}>
              <Text style={[styles.widgetHintTitle, { color: tokens.ink }]}>Widget màn hình chính Android</Text>
              <Text style={[styles.widgetHintBody, { color: tokens.inkSecondary }]}>
                Nhấn giữ màn hình chính Android → Chọn Tiện ích (Widgets) → Tìm "imin · Ảnh bạn bè" để ảnh mới nhất
                của bạn bè tự động hiện ngoài màn hình chính.
              </Text>
            </View>
          </ScrollView>
        </SafeAreaView>
      </Modal>
    </View>
  );
}

function ZoomedMomentPage({
  item,
  active,
  currentUserId,
  onReact,
}: {
  item: MomentItem;
  active: boolean;
  currentUserId: string;
  onReact: (emoji: string) => void;
}) {
  const created = new Date(item.created_at);
  const myReaction = item.reactions.find((r) => r.user_id === currentUserId)?.emoji;
  const senderLabel = item.sender_id === currentUserId ? 'Bạn' : item.sender?.display_name ?? 'Bạn bè';

  return (
    <View style={styles.viewerPage}>
      <View style={styles.viewerCard}>
        {item.media_type === 'video' ? (
          <MomentVideo uri={item.media_url} active={active} />
        ) : (
          <Image source={{ uri: item.media_url }} style={StyleSheet.absoluteFill} resizeMode="cover" />
        )}
        <LinearGradient colors={['rgba(0,0,0,0.45)', 'transparent', 'rgba(0,0,0,0.72)']} style={StyleSheet.absoluteFill}>
          <View style={styles.viewerCardTop}>
            <View style={styles.senderPill}>
              <Text style={styles.senderText}>{senderLabel}</Text>
            </View>
            <Text style={styles.timeText}>{DayText.clockFromDate(created)}</Text>
          </View>
          {item.caption ? (
            <View style={styles.captionWrap}>
              <Text style={styles.captionText}>{item.caption}</Text>
            </View>
          ) : null}
        </LinearGradient>
      </View>

      <View style={styles.viewerReactionRow}>
        {REACTIONS.map((emoji) => {
          const count = item.reactions.filter((r) => r.emoji === emoji).length;
          const isMine = myReaction === emoji;
          return (
            <Pressable
              key={emoji}
              onPress={() => {
                void Haptics.selectionAsync();
                onReact(emoji);
              }}
              style={[styles.viewerReactionBtn, isMine && styles.viewerReactionBtnActive]}
            >
              <Text style={styles.reactionEmoji}>{emoji}</Text>
              {count > 0 ? <Text style={styles.viewerReactionCount}>{count}</Text> : null}
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, paddingTop: 12 },
  centerWrap: { flex: 1, justifyContent: 'center', alignItems: 'center' },
  authContainer: { flexGrow: 1, justifyContent: 'center', padding: 20 },
  glassCard: { borderRadius: 26, padding: 20, borderWidth: 1, gap: 12 },
  cardHeading: { fontSize: 18, fontWeight: '700' },
  cardSub: { fontSize: 13, lineHeight: 19 },
  authTitle: { fontSize: 24, fontWeight: '700' },
  input: { borderRadius: 14, borderWidth: 1, paddingHorizontal: 14, paddingVertical: 12, fontSize: 15 },
  primaryBtn: { borderRadius: 16, paddingVertical: 14, alignItems: 'center', marginTop: 4 },
  primaryBtnText: { color: '#FFFFFF', fontSize: 16, fontWeight: '700' },
  switchBtn: { alignItems: 'center', paddingVertical: 8 },
  switchBtnText: { fontSize: 13, fontWeight: '600' },

  headerRow: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 20,
    marginBottom: 10,
    gap: 8,
  },
  headerLeft: { flex: 1, minWidth: 0 },
  title: { fontSize: 26, fontWeight: '700' },
  subHandle: { fontSize: 12, fontWeight: '500' },
  headerActions: { flexDirection: 'row', alignItems: 'center', gap: 6, flexShrink: 0 },
  iconPill: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 4,
    paddingHorizontal: 10,
    paddingVertical: 7,
    borderRadius: 18,
    borderWidth: 1,
  },
  iconPillText: { fontSize: 12, fontWeight: '600' },
  iconBtn: { width: 36, height: 36, borderRadius: 18, borderWidth: 1, alignItems: 'center', justifyContent: 'center' },

  dropdownSection: { paddingHorizontal: 20, marginBottom: 10, zIndex: 10 },
  dropdownTrigger: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 14,
    paddingVertical: 11,
    borderRadius: 16,
    borderWidth: 1,
  },
  dropdownTriggerLeft: { flexDirection: 'row', alignItems: 'center', gap: 8, flex: 1, minWidth: 0 },
  dropdownTriggerText: { fontSize: 14, fontWeight: '600' },
  dropdownPanel: {
    marginTop: 6,
    borderRadius: 16,
    borderWidth: 1,
    overflow: 'hidden',
  },
  dropdownItem: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 14,
    paddingVertical: 11,
    gap: 10,
  },
  dropdownItemText: { fontSize: 14, fontWeight: '600' },
  dropdownItemSub: { fontSize: 12 },

  gridList: { flex: 1 },
  dayGroupsContent: { paddingHorizontal: 16, paddingBottom: 24, gap: 14 },
  dayCard: { borderRadius: 22, borderWidth: 1, padding: 10, gap: 8 },
  dayCardHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 4,
  },
  dayCardTitle: { fontSize: 15, fontWeight: '700' },
  dayCardCount: { fontSize: 12, fontWeight: '600' },
  dayGrid: { flexDirection: 'row', flexWrap: 'wrap' },
  gridCellSlot: { width: '33.3333%', padding: 3, aspectRatio: 0.78 },
  gridCard: { flex: 1, borderRadius: 12, overflow: 'hidden' },
  videoGridPlaceholder: { flex: 1, alignItems: 'center', justifyContent: 'center', backgroundColor: '#252038' },
  videoBadge: {
    position: 'absolute',
    top: 6,
    right: 6,
    width: 20,
    height: 20,
    borderRadius: 10,
    backgroundColor: 'rgba(0,0,0,0.55)',
    alignItems: 'center',
    justifyContent: 'center',
  },
  gridScrim: { position: 'absolute', left: 0, right: 0, bottom: 0, padding: 7, paddingTop: 24 },
  gridSender: { color: '#FFFFFF', fontSize: 11, fontWeight: '700' },
  gridTime: { color: 'rgba(255,255,255,0.8)', fontSize: 10, fontWeight: '500' },

  emptyCard: { borderRadius: 24, padding: 28, borderWidth: 1, alignItems: 'center', gap: 10, marginTop: 12 },
  emptyText: { fontSize: 14, textAlign: 'center', lineHeight: 20 },

  viewerRoot: { flex: 1, backgroundColor: '#000000' },
  viewerHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 20,
    paddingVertical: 10,
  },
  viewerCounter: { color: 'rgba(255,255,255,0.8)', fontSize: 14, fontWeight: '600' },
  viewerCloseBtn: {
    width: 40,
    height: 40,
    borderRadius: 20,
    backgroundColor: 'rgba(255,255,255,0.14)',
    alignItems: 'center',
    justifyContent: 'center',
  },
  viewerPage: { width: SCREEN_W, flex: 1, justifyContent: 'center', paddingHorizontal: 18, paddingBottom: 20, gap: 16 },
  viewerCard: { flex: 1, maxHeight: SCREEN_H * 0.68, borderRadius: 32, overflow: 'hidden', backgroundColor: '#1C1A2E' },
  viewerCardTop: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', padding: 16 },
  senderPill: { backgroundColor: 'rgba(0,0,0,0.48)', paddingHorizontal: 12, paddingVertical: 6, borderRadius: 14 },
  senderText: { color: '#FFFFFF', fontSize: 14, fontWeight: '700' },
  timeText: { color: 'rgba(255,255,255,0.88)', fontSize: 13, fontWeight: '600' },
  captionWrap: {
    marginTop: 'auto',
    alignSelf: 'center',
    marginBottom: 16,
    marginHorizontal: 16,
    backgroundColor: 'rgba(0,0,0,0.58)',
    paddingHorizontal: 14,
    paddingVertical: 8,
    borderRadius: 16,
  },
  captionText: { color: '#FFFFFF', fontSize: 14, fontWeight: '600', textAlign: 'center' },
  viewerReactionRow: { flexDirection: 'row', justifyContent: 'space-around', gap: 8 },
  viewerReactionBtn: {
    flex: 1,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 4,
    paddingVertical: 10,
    borderRadius: 18,
    backgroundColor: 'rgba(255,255,255,0.12)',
  },
  viewerReactionBtnActive: { backgroundColor: 'rgba(242,107,51,0.35)', borderColor: '#F26B33', borderWidth: 1 },
  reactionEmoji: { fontSize: 18 },
  viewerReactionCount: { color: '#FFFFFF', fontSize: 12, fontWeight: '700' },

  modalRoot: { flex: 1 },
  modalHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 20,
    paddingVertical: 12,
  },
  modalTitle: { fontSize: 22, fontWeight: '700' },
  modalContent: { padding: 20, gap: 14 },

  statsFilterCard: { borderRadius: 18, padding: 14, gap: 12 },
  dateRow: { flexDirection: 'row', gap: 10 },
  dateBox: { flex: 1, borderRadius: 14, borderWidth: 1, padding: 10, gap: 2 },
  dateBoxLabel: { fontSize: 11, fontWeight: '600' },
  dateBoxValue: { fontSize: 15, fontWeight: '700' },
  workdaysToggleRow: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' },
  workdaysToggleText: { fontSize: 14, fontWeight: '600' },
  statPersonCard: { borderRadius: 18, padding: 14, gap: 8 },
  statPersonTop: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', gap: 8 },
  statBadge: { paddingHorizontal: 10, paddingVertical: 5, borderRadius: 12 },
  statBadgeText: { fontSize: 12, fontWeight: '700' },
  statOkText: { color: '#2D8A57', fontSize: 13, fontWeight: '600' },
  statIssues: { gap: 4 },
  statWarnRed: { color: '#D94343', fontSize: 13, fontWeight: '600' },
  statWarnAmber: { color: '#B27A00', fontSize: 13, fontWeight: '600' },
  statWarnOrange: { color: '#D95D24', fontSize: 13, fontWeight: '600' },

  addRow: { flexDirection: 'row', gap: 10 },
  addInput: { flex: 1, borderRadius: 14, paddingHorizontal: 14, paddingVertical: 11, fontSize: 15 },
  addBtn: { borderRadius: 14, paddingHorizontal: 18, justifyContent: 'center' },
  addBtnText: { color: '#FFFFFF', fontWeight: '700', fontSize: 14 },
  sectionBlock: { gap: 8 },
  sectionLabel: { fontSize: 12, fontWeight: '700' },
  friendRow: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    padding: 14,
    borderRadius: 16,
  },
  friendName: { fontSize: 15, fontWeight: '700' },
  friendHandle: { fontSize: 12 },
  friendActions: { flexDirection: 'row', gap: 8 },
  smallBtn: { paddingHorizontal: 12, paddingVertical: 7, borderRadius: 12 },
  smallBtnText: { color: '#FFFFFF', fontSize: 12, fontWeight: '700' },
  smallBtnTextDark: { fontSize: 12, fontWeight: '600' },
  emptySmall: { fontSize: 13 },
  widgetHintBox: { borderRadius: 16, padding: 14, gap: 4 },
  widgetHintTitle: { fontSize: 14, fontWeight: '700' },
  widgetHintBody: { fontSize: 12, lineHeight: 18 },
});
