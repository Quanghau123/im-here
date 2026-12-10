import { Ionicons } from '@expo/vector-icons';
import * as Haptics from 'expo-haptics';
import { LinearGradient } from 'expo-linear-gradient';
import { useVideoPlayer, VideoView } from 'expo-video';
import React, { useMemo, useState } from 'react';
import {
  ActivityIndicator,
  Alert,
  Image,
  Modal,
  Pressable,
  RefreshControl,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { type CameraCaptureResult, SelfieCameraModal } from '../components/SelfieCameraModal.tsx';
import * as DayText from '../core/dayText.ts';
import { currentSky, skyTokens } from '../core/sky.ts';
import { useAttendance } from '../services/attendanceStore.tsx';
import { type MomentItem, useSocial } from '../services/socialService.tsx';

const REACTIONS = ['❤️', '🔥', '😂', '🥹', '👍'];

function MomentVideo({ uri }: { uri: string }) {
  const player = useVideoPlayer(uri, (p) => {
    p.loop = true;
    p.muted = true;
    p.play();
  });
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
    publishMoment,
    toggleReaction,
  } = useSocial();

  const [isRegister, setIsRegister] = useState(false);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [username, setUsername] = useState('');
  const [displayName, setDisplayName] = useState('');
  const [authBusy, setAuthBusy] = useState(false);

  const [filterUserId, setFilterUserId] = useState<string | null>(null);
  const [friendsModalOpen, setFriendsModalOpen] = useState(false);
  const [friendUsernameInput, setFriendUsernameInput] = useState('');
  const [refreshing, setRefreshing] = useState(false);

  const [cameraOpen, setCameraOpen] = useState(false);
  const [draftCapture, setDraftCapture] = useState<CameraCaptureResult | null>(null);
  const [draftCaption, setDraftCaption] = useState('');
  const [selectedRecipients, setSelectedRecipients] = useState<string[]>([]);
  const [publishing, setPublishing] = useState(false);

  const filteredMoments = useMemo(() => {
    if (!filterUserId) return moments;
    return moments.filter((m) => m.sender_id === filterUserId);
  }, [filterUserId, moments]);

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

  const handlePublish = async () => {
    if (!draftCapture || publishing) return;
    setPublishing(true);
    try {
      await publishMoment({
        uri: draftCapture.uri,
        mediaType: draftCapture.type,
        caption: draftCaption,
        recipientIds: selectedRecipients.length > 0 ? selectedRecipients : null,
      });
      setDraftCapture(null);
      setDraftCaption('');
      setSelectedRecipients([]);
      void Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
    } catch (err) {
      Alert.alert('Đăng thất bại', err instanceof Error ? err.message : 'Không thể tải ảnh lên.');
    } finally {
      setPublishing(false);
    }
  };

  if (!configured) {
    return (
      <View style={[styles.centerWrap, { paddingHorizontal: 24 }]}>
        <View style={[styles.glassCard, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}>
          <Ionicons name="cloud-offline-outline" size={36} color={tokens.accent} />
          <Text style={[styles.cardHeading, { color: tokens.ink }]}>Chưa kết nối Supabase</Text>
          <Text style={[styles.cardSub, { color: tokens.inkSecondary }]}>
            Tạo project miễn phí trên Supabase, chạy file supabase/schema.sql và điền EXPO_PUBLIC_SUPABASE_URL +
            EXPO_PUBLIC_SUPABASE_ANON_KEY vào mobile/.env để bật kết bạn, feed Locket và Push Notification.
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
            Kết bạn nhiều người để chia sẻ ảnh trực tiếp và hiện trên Widget màn hình chính.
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
        <View>
          <Text style={[styles.title, { color: tokens.ink }]}>Bạn bè</Text>
          <Text style={[styles.subHandle, { color: tokens.inkSecondary }]}>
            @{profile?.username ?? 'user'} · {friends.length} bạn
          </Text>
        </View>
        <View style={styles.headerActions}>
          <Pressable
            onPress={() => setFriendsModalOpen(true)}
            style={[styles.iconPill, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}
          >
            <Ionicons name="people" size={16} color={tokens.ink} />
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

      {/* Friend Filter Bar */}
      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.filterRow}>
        <Pressable
          onPress={() => setFilterUserId(null)}
          style={[
            styles.filterChip,
            { backgroundColor: filterUserId === null ? tokens.ink : tokens.glassCard, borderColor: tokens.glassBorder },
          ]}
        >
          <Text style={[styles.filterText, { color: filterUserId === null ? tokens.inkInverse : tokens.ink }]}>
            Tất cả
          </Text>
        </Pressable>
        {friends.map((f) => {
          const active = filterUserId === f.otherProfile.id;
          return (
            <Pressable
              key={f.id}
              onPress={() => setFilterUserId(active ? null : f.otherProfile.id)}
              style={[
                styles.filterChip,
                { backgroundColor: active ? tokens.ink : tokens.glassCard, borderColor: tokens.glassBorder },
              ]}
            >
              <Text style={[styles.filterText, { color: active ? tokens.inkInverse : tokens.ink }]}>
                {f.otherProfile.display_name}
              </Text>
            </Pressable>
          );
        })}
      </ScrollView>

      {/* Feed */}
      <ScrollView
        style={styles.feedScroll}
        contentContainerStyle={styles.feedContent}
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
        <Pressable
          onPress={() => setCameraOpen(true)}
          style={[styles.captureBanner, { backgroundColor: tokens.viewfinderBg, borderColor: tokens.viewfinderBorder }]}
        >
          <View style={[styles.captureCircle, { backgroundColor: tokens.accent }]}>
            <Ionicons name="camera" size={24} color="#FFFFFF" />
          </View>
          <View style={styles.captureInfo}>
            <Text style={styles.captureTitle}>Gửi khoảnh khắc mới</Text>
            <Text style={styles.captureSub}>Chụp ảnh hoặc quay clip 3s hiện lên Widget của bạn bè</Text>
          </View>
        </Pressable>

        {filteredMoments.length === 0 ? (
          <View style={[styles.emptyCard, { backgroundColor: tokens.softCardSurface, borderColor: tokens.softCardBorder }]}>
            <Text style={[styles.emptyText, { color: tokens.inkSecondary }]}>
              Chưa có ảnh nào. Hãy kết bạn hoặc gửi ảnh đầu tiên!
            </Text>
          </View>
        ) : (
          filteredMoments.map((m) => (
            <MomentCard
              key={m.id}
              item={m}
              currentUserId={session.user.id}
              tokens={tokens}
              onReact={(emoji) => void toggleReaction(m.id, emoji)}
            />
          ))
        )}
      </ScrollView>

      {/* Camera Modal */}
      <SelfieCameraModal
        visible={cameraOpen}
        onCancel={() => setCameraOpen(false)}
        onCaptured={(res) => {
          setCameraOpen(false);
          setDraftCapture(res);
        }}
      />

      {/* Compose Moment Modal */}
      <Modal visible={Boolean(draftCapture)} animationType="slide" presentationStyle="fullScreen">
        <SafeAreaView style={styles.composeRoot}>
          <View style={styles.composeTop}>
            <Pressable onPress={() => setDraftCapture(null)} style={styles.iconBtnDark}>
              <Ionicons name="close" size={24} color="#FFFFFF" />
            </Pressable>
            <Text style={styles.composeHeaderTitle}>Gửi tới bạn bè</Text>
            <View style={{ width: 40 }} />
          </View>

          {draftCapture ? (
            <View style={styles.composePreview}>
              {draftCapture.type === 'photo' ? (
                <Image source={{ uri: draftCapture.uri }} style={StyleSheet.absoluteFill} resizeMode="cover" />
              ) : (
                <MomentVideo uri={draftCapture.uri} />
              )}
            </View>
          ) : null}

          <TextInput
            value={draftCaption}
            onChangeText={setDraftCaption}
            maxLength={120}
            placeholder="Thêm lời nhắn ngắn..."
            placeholderTextColor="rgba(255,255,255,0.6)"
            style={styles.composeInput}
          />

          <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.recipientRow}>
            <Pressable
              onPress={() => setSelectedRecipients([])}
              style={[styles.recipientChip, selectedRecipients.length === 0 && styles.recipientChipActive]}
            >
              <Text style={styles.recipientText}>Tất cả bạn bè ({friends.length})</Text>
            </Pressable>
            {friends.map((f) => {
              const id = f.otherProfile.id;
              const active = selectedRecipients.includes(id);
              return (
                <Pressable
                  key={id}
                  onPress={() =>
                    setSelectedRecipients((prev) =>
                      prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]
                    )
                  }
                  style={[styles.recipientChip, active && styles.recipientChipActive]}
                >
                  <Text style={styles.recipientText}>{f.otherProfile.display_name}</Text>
                </Pressable>
              );
            })}
          </ScrollView>

          <Pressable
            onPress={() => void handlePublish()}
            disabled={publishing}
            style={[styles.sendBtn, { backgroundColor: '#F26B33' }]}
          >
            <Text style={styles.sendBtnText}>{publishing ? 'Đang gửi...' : 'Gửi ngay'}</Text>
          </Pressable>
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
                    <View>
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
                    <View>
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
                    <View>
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

function MomentCard({
  item,
  currentUserId,
  tokens,
  onReact,
}: {
  item: MomentItem;
  currentUserId: string;
  tokens: ReturnType<typeof skyTokens>;
  onReact: (emoji: string) => void;
}) {
  const created = new Date(item.created_at);
  const myReaction = item.reactions.find((r) => r.user_id === currentUserId)?.emoji;

  return (
    <View style={[styles.momentCard, { backgroundColor: tokens.glassCard, borderColor: tokens.glassBorder }]}>
      <View style={styles.momentMedia}>
        {item.media_type === 'video' ? (
          <MomentVideo uri={item.media_url} />
        ) : (
          <Image source={{ uri: item.media_url }} style={StyleSheet.absoluteFill} resizeMode="cover" />
        )}
        <LinearGradient colors={['rgba(0,0,0,0.45)', 'transparent', 'rgba(0,0,0,0.65)']} style={StyleSheet.absoluteFill}>
          <View style={styles.momentTop}>
            <View style={styles.senderPill}>
              <Text style={styles.senderText}>
                {item.sender_id === currentUserId ? 'Bạn' : item.sender?.display_name ?? 'Bạn bè'}
              </Text>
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

      <View style={styles.reactionRow}>
        {REACTIONS.map((emoji) => {
          const count = item.reactions.filter((r) => r.emoji === emoji).length;
          const active = myReaction === emoji;
          return (
            <Pressable
              key={emoji}
              onPress={() => {
                void Haptics.selectionAsync();
                onReact(emoji);
              }}
              style={[
                styles.reactionBtn,
                { backgroundColor: active ? tokens.accentRingFill : tokens.surface },
                active && { borderColor: tokens.accent, borderWidth: 1 },
              ]}
            >
              <Text style={styles.reactionEmoji}>{emoji}</Text>
              {count > 0 ? <Text style={[styles.reactionCount, { color: tokens.ink }]}>{count}</Text> : null}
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
  },
  title: { fontSize: 30, fontWeight: '700' },
  subHandle: { fontSize: 13, fontWeight: '500' },
  headerActions: { flexDirection: 'row', alignItems: 'center', gap: 8 },
  iconPill: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    paddingHorizontal: 12,
    paddingVertical: 8,
    borderRadius: 20,
    borderWidth: 1,
  },
  iconPillText: { fontSize: 13, fontWeight: '600' },
  iconBtn: { width: 38, height: 38, borderRadius: 19, borderWidth: 1, alignItems: 'center', justifyContent: 'center' },
  filterRow: { paddingHorizontal: 20, gap: 8, paddingBottom: 10 },
  filterChip: { paddingHorizontal: 14, paddingVertical: 7, borderRadius: 18, borderWidth: 1 },
  filterText: { fontSize: 13, fontWeight: '600' },
  feedScroll: { flex: 1 },
  feedContent: { paddingHorizontal: 20, paddingBottom: 24, gap: 14 },
  captureBanner: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 14,
    padding: 16,
    borderRadius: 24,
    borderWidth: 1,
  },
  captureCircle: { width: 48, height: 48, borderRadius: 24, alignItems: 'center', justifyContent: 'center' },
  captureInfo: { flex: 1 },
  captureTitle: { color: '#FFFFFF', fontSize: 16, fontWeight: '700' },
  captureSub: { color: 'rgba(255,255,255,0.75)', fontSize: 12, marginTop: 2 },
  emptyCard: { borderRadius: 24, padding: 28, borderWidth: 1, alignItems: 'center' },
  emptyText: { fontSize: 14, textAlign: 'center' },
  momentCard: { borderRadius: 28, borderWidth: 1, overflow: 'hidden', padding: 10, gap: 10 },
  momentMedia: { width: '100%', aspectRatio: 0.85, borderRadius: 22, overflow: 'hidden', backgroundColor: '#1C1A2E' },
  momentTop: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    padding: 14,
  },
  senderPill: { backgroundColor: 'rgba(0,0,0,0.45)', paddingHorizontal: 10, paddingVertical: 5, borderRadius: 12 },
  senderText: { color: '#FFFFFF', fontSize: 13, fontWeight: '700' },
  timeText: { color: 'rgba(255,255,255,0.85)', fontSize: 12, fontWeight: '600' },
  captionWrap: {
    marginTop: 'auto',
    alignSelf: 'center',
    marginBottom: 14,
    marginHorizontal: 14,
    backgroundColor: 'rgba(0,0,0,0.55)',
    paddingHorizontal: 14,
    paddingVertical: 8,
    borderRadius: 16,
  },
  captionText: { color: '#FFFFFF', fontSize: 14, fontWeight: '600', textAlign: 'center' },
  reactionRow: { flexDirection: 'row', justifyContent: 'space-around', gap: 6 },
  reactionBtn: {
    flex: 1,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 4,
    paddingVertical: 8,
    borderRadius: 16,
  },
  reactionEmoji: { fontSize: 16 },
  reactionCount: { fontSize: 12, fontWeight: '700' },
  composeRoot: { flex: 1, backgroundColor: '#000000', padding: 16, gap: 14 },
  composeTop: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' },
  iconBtnDark: { width: 40, height: 40, alignItems: 'center', justifyContent: 'center' },
  composeHeaderTitle: { color: '#FFFFFF', fontSize: 17, fontWeight: '700' },
  composePreview: { flex: 1, borderRadius: 28, overflow: 'hidden', backgroundColor: '#1C1A2E' },
  composeInput: {
    backgroundColor: 'rgba(255,255,255,0.12)',
    color: '#FFFFFF',
    borderRadius: 16,
    paddingHorizontal: 16,
    paddingVertical: 12,
    fontSize: 15,
  },
  recipientRow: { gap: 8, maxHeight: 40, alignItems: 'center' },
  recipientChip: {
    paddingHorizontal: 14,
    paddingVertical: 8,
    borderRadius: 18,
    backgroundColor: 'rgba(255,255,255,0.14)',
  },
  recipientChipActive: { backgroundColor: '#F26B33' },
  recipientText: { color: '#FFFFFF', fontSize: 13, fontWeight: '600' },
  sendBtn: { borderRadius: 20, paddingVertical: 15, alignItems: 'center' },
  sendBtnText: { color: '#FFFFFF', fontSize: 16, fontWeight: '700' },
  modalRoot: { flex: 1 },
  modalHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 20,
    paddingVertical: 12,
  },
  modalTitle: { fontSize: 22, fontWeight: '700' },
  modalContent: { padding: 20, gap: 16 },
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
