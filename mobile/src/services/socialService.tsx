import type { Session } from '@supabase/supabase-js';
import Constants from 'expo-constants';
import { File } from 'expo-file-system';
import { manipulateAsync, SaveFormat } from 'expo-image-manipulator';
import * as Notifications from 'expo-notifications';
import React, { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import { Platform } from 'react-native';
import { syncLatestMomentToWidget } from '../widget/widgetTaskHandler.tsx';
import { requestNotificationPermissions } from './reminderService.ts';
import { isSupabaseConfigured, supabase } from './supabaseClient.ts';

export interface SocialProfile {
  id: string;
  username: string;
  display_name: string;
  expo_push_token: string | null;
}

export interface FriendshipItem {
  id: string;
  requester_id: string;
  addressee_id: string;
  status: 'pending' | 'accepted';
  created_at: string;
  otherProfile: SocialProfile;
}

export interface MomentReaction {
  id: string;
  moment_id: string;
  user_id: string;
  emoji: string;
}

export interface MomentItem {
  id: string;
  sender_id: string;
  media_path: string;
  media_url: string;
  media_type: 'photo' | 'video';
  caption: string;
  recipient_ids: string[] | null;
  created_at: string;
  sender: SocialProfile | null;
  reactions: MomentReaction[];
}

interface SocialContextValue {
  configured: boolean;
  loading: boolean;
  session: Session | null;
  profile: SocialProfile | null;
  friends: FriendshipItem[];
  incomingRequests: FriendshipItem[];
  outgoingRequests: FriendshipItem[];
  moments: MomentItem[];
  signIn: (email: string, password: string) => Promise<void>;
  signUp: (email: string, password: string, username: string, displayName: string) => Promise<void>;
  signOut: () => Promise<void>;
  refreshAll: () => Promise<void>;
  sendFriendRequest: (username: string) => Promise<void>;
  acceptFriendRequest: (friendshipId: string) => Promise<void>;
  removeFriendship: (friendshipId: string) => Promise<void>;
  publishMoment: (input: {
    uri: string;
    mediaType: 'photo' | 'video';
    caption: string;
    recipientIds?: string[] | null;
  }) => Promise<void>;
  toggleReaction: (momentId: string, emoji: string) => Promise<void>;
  registerPushToken: () => Promise<void>;
}

const SocialContext = createContext<SocialContextValue | null>(null);

export function SocialProvider({ children }: { children: React.ReactNode }) {
  const [loading, setLoading] = useState(true);
  const [session, setSession] = useState<Session | null>(null);
  const [profile, setProfile] = useState<SocialProfile | null>(null);
  const [friendships, setFriendships] = useState<FriendshipItem[]>([]);
  const [moments, setMoments] = useState<MomentItem[]>([]);

  const loadDataForUser = useCallback(async (userId: string) => {
    if (!supabase) return;

    const { data: prof } = await supabase
      .from('profiles')
      .select('id, username, display_name, expo_push_token')
      .eq('id', userId)
      .maybeSingle();

    setProfile((prof as SocialProfile | null) ?? null);

    const { data: rawFriends } = await supabase
      .from('friendships')
      .select('id, requester_id, addressee_id, status, created_at')
      .or(`requester_id.eq.${userId},addressee_id.eq.${userId}`)
      .order('created_at', { ascending: false });

    const otherIds = Array.from(
      new Set(
        (rawFriends ?? []).map((f) =>
          f.requester_id === userId ? (f.addressee_id as string) : (f.requester_id as string)
        )
      )
    );

    const profileMap = new Map<string, SocialProfile>();
    if (prof) profileMap.set(userId, prof as SocialProfile);

    if (otherIds.length > 0) {
      const { data: otherProfiles } = await supabase
        .from('profiles')
        .select('id, username, display_name, expo_push_token')
        .in('id', otherIds);
      for (const p of otherProfiles ?? []) {
        profileMap.set(p.id as string, p as SocialProfile);
      }
    }

    const mappedFriends: FriendshipItem[] = (rawFriends ?? [])
      .map((f) => {
        const otherId = f.requester_id === userId ? (f.addressee_id as string) : (f.requester_id as string);
        const other = profileMap.get(otherId);
        if (!other) return null;
        return {
          id: f.id as string,
          requester_id: f.requester_id as string,
          addressee_id: f.addressee_id as string,
          status: f.status as 'pending' | 'accepted',
          created_at: f.created_at as string,
          otherProfile: other,
        };
      })
      .filter((x): x is FriendshipItem => x !== null);

    setFriendships(mappedFriends);

    const { data: rawMoments } = await supabase
      .from('moments')
      .select('id, sender_id, media_path, media_type, caption, recipient_ids, created_at')
      .order('created_at', { ascending: false })
      .limit(50);

    const momentIds = (rawMoments ?? []).map((m) => m.id as string);
    const reactionsByMoment = new Map<string, MomentReaction[]>();
    if (momentIds.length > 0) {
      const { data: rawReactions } = await supabase
        .from('moment_reactions')
        .select('id, moment_id, user_id, emoji')
        .in('moment_id', momentIds);
      for (const r of rawReactions ?? []) {
        const mid = r.moment_id as string;
        const list = reactionsByMoment.get(mid) ?? [];
        list.push(r as MomentReaction);
        reactionsByMoment.set(mid, list);
      }
    }

    const mappedMoments: MomentItem[] = (rawMoments ?? []).map((m) => {
      const path = m.media_path as string;
      const { data: pub } = supabase!.storage.from('moments').getPublicUrl(path);
      return {
        id: m.id as string,
        sender_id: m.sender_id as string,
        media_path: path,
        media_url: pub.publicUrl,
        media_type: (m.media_type as 'photo' | 'video') ?? 'photo',
        caption: (m.caption as string) ?? '',
        recipient_ids: (m.recipient_ids as string[] | null) ?? null,
        created_at: m.created_at as string,
        sender: profileMap.get(m.sender_id as string) ?? null,
        reactions: reactionsByMoment.get(m.id as string) ?? [],
      };
    });

    setMoments(mappedMoments);

    const latestFriendPhoto =
      mappedMoments.find((m) => m.sender_id !== userId && m.media_type === 'photo') ??
      mappedMoments.find((m) => m.media_type === 'photo') ??
      null;

    if (latestFriendPhoto) {
      await syncLatestMomentToWidget({
        id: latestFriendPhoto.id,
        senderName: latestFriendPhoto.sender?.display_name ?? 'Bạn bè',
        caption: latestFriendPhoto.caption,
        imageUrl: latestFriendPhoto.media_url,
        createdAt: latestFriendPhoto.created_at,
      });
    } else {
      await syncLatestMomentToWidget(null);
    }
  }, []);

  const refreshAll = useCallback(async () => {
    if (!supabase || !session?.user?.id) return;
    await loadDataForUser(session.user.id);
  }, [loadDataForUser, session?.user?.id]);

  const registerPushToken = useCallback(async () => {
    if (!supabase || !session?.user?.id || Platform.OS === 'web') return;
    try {
      const granted = await requestNotificationPermissions();
      if (!granted) return;
      const projectId =
        Constants.expoConfig?.extra?.eas?.projectId ?? Constants.easConfig?.projectId;
      if (!projectId) return;
      const tokenResult = await Notifications.getExpoPushTokenAsync({ projectId });
      if (!tokenResult.data) return;
      await supabase
        .from('profiles')
        .update({ expo_push_token: tokenResult.data, updated_at: new Date().toISOString() })
        .eq('id', session.user.id);
    } catch {
      // Ignore push token failures on simulators or unconfigured devices.
    }
  }, [session?.user?.id]);

  useEffect(() => {
    if (!supabase) {
      setLoading(false);
      return;
    }

    let mounted = true;
    void supabase.auth.getSession().then(async ({ data }) => {
      if (!mounted) return;
      setSession(data.session ?? null);
      if (data.session?.user?.id) {
        await loadDataForUser(data.session.user.id);
      }
      if (mounted) setLoading(false);
    });

    const { data: sub } = supabase.auth.onAuthStateChange((_event, nextSession) => {
      setSession(nextSession);
      if (nextSession?.user?.id) {
        void loadDataForUser(nextSession.user.id);
      } else {
        setProfile(null);
        setFriendships([]);
        setMoments([]);
      }
    });

    return () => {
      mounted = false;
      sub.subscription.unsubscribe();
    };
  }, [loadDataForUser]);

  useEffect(() => {
    if (!supabase || !session?.user?.id) return;
    void registerPushToken();

    const channel = supabase
      .channel(`social:${session.user.id}`)
      .on('postgres_changes', { event: '*', schema: 'public', table: 'moments' }, () => {
        void loadDataForUser(session.user.id);
      })
      .on('postgres_changes', { event: '*', schema: 'public', table: 'moment_reactions' }, () => {
        void loadDataForUser(session.user.id);
      })
      .on('postgres_changes', { event: '*', schema: 'public', table: 'friendships' }, () => {
        void loadDataForUser(session.user.id);
      })
      .subscribe();

    return () => {
      void supabase!.removeChannel(channel);
    };
  }, [loadDataForUser, registerPushToken, session?.user?.id]);

  const signIn = useCallback(async (email: string, password: string) => {
    if (!supabase) throw new Error('Chưa cấu hình Supabase.');
    const { error } = await supabase.auth.signInWithPassword({ email: email.trim(), password });
    if (error) throw error;
  }, []);

  const signUp = useCallback(
    async (email: string, password: string, username: string, displayName: string) => {
      if (!supabase) throw new Error('Chưa cấu hình Supabase.');
      const cleanUsername = username.trim().toLowerCase();
      if (!/^[a-z0-9_]{3,24}$/.test(cleanUsername)) {
        throw new Error('Username gồm 3–24 ký tự thường, số hoặc dấu gạch dưới.');
      }
      const { data, error } = await supabase.auth.signUp({
        email: email.trim(),
        password,
      });
      if (error) throw error;
      if (!data.user) throw new Error('Không tạo được tài khoản.');

      const { error: profError } = await supabase.from('profiles').insert({
        id: data.user.id,
        username: cleanUsername,
        display_name: displayName.trim() || cleanUsername,
      });
      if (profError) throw profError;
      await loadDataForUser(data.user.id);
    },
    [loadDataForUser]
  );

  const signOut = useCallback(async () => {
    if (!supabase) return;
    await supabase.auth.signOut();
    await syncLatestMomentToWidget(null);
  }, []);

  const sendFriendRequest = useCallback(
    async (username: string) => {
      if (!supabase || !session?.user?.id) throw new Error('Chưa đăng nhập.');
      const target = username.trim().toLowerCase();
      if (!target) throw new Error('Nhập username bạn bè.');

      const { data: found, error: findErr } = await supabase
        .from('profiles')
        .select('id, username')
        .eq('username', target)
        .maybeSingle();

      if (findErr) throw findErr;
      if (!found) throw new Error(`Không tìm thấy @${target}.`);
      if (found.id === session.user.id) throw new Error('Không thể kết bạn với chính mình.');

      const { error } = await supabase.from('friendships').insert({
        requester_id: session.user.id,
        addressee_id: found.id,
        status: 'pending',
      });
      if (error) {
        if (error.code === '23505') throw new Error('Đã gửi lời mời hoặc đã là bạn bè.');
        throw error;
      }
      await refreshAll();
    },
    [refreshAll, session?.user?.id]
  );

  const acceptFriendRequest = useCallback(
    async (friendshipId: string) => {
      if (!supabase) return;
      const { error } = await supabase
        .from('friendships')
        .update({ status: 'accepted' })
        .eq('id', friendshipId);
      if (error) throw error;
      await refreshAll();
    },
    [refreshAll]
  );

  const removeFriendship = useCallback(
    async (friendshipId: string) => {
      if (!supabase) return;
      const { error } = await supabase.from('friendships').delete().eq('id', friendshipId);
      if (error) throw error;
      await refreshAll();
    },
    [refreshAll]
  );

  const publishMoment = useCallback(
    async (input: {
      uri: string;
      mediaType: 'photo' | 'video';
      caption: string;
      recipientIds?: string[] | null;
    }) => {
      if (!supabase || !session?.user?.id) throw new Error('Chưa đăng nhập.');
      const userId = session.user.id;
      let uploadUri = input.uri;
      const ext = input.mediaType === 'video' ? 'mp4' : 'jpg';
      const contentType = input.mediaType === 'video' ? 'video/mp4' : 'image/jpeg';

      if (input.mediaType === 'photo') {
        const manipulated = await manipulateAsync(
          input.uri,
          [{ resize: { width: 1080 } }],
          { compress: 0.8, format: SaveFormat.JPEG }
        );
        uploadUri = manipulated.uri;
      }

      const fileBytes = await new File(uploadUri).bytes();
      const mediaPath = `${userId}/${Date.now()}.${ext}`;

      const { error: uploadErr } = await supabase.storage
        .from('moments')
        .upload(mediaPath, fileBytes, { contentType, upsert: false });
      if (uploadErr) throw uploadErr;

      const { error: insertErr } = await supabase.from('moments').insert({
        sender_id: userId,
        media_path: mediaPath,
        media_type: input.mediaType,
        caption: input.caption.trim().slice(0, 120),
        recipient_ids: input.recipientIds && input.recipientIds.length > 0 ? input.recipientIds : null,
      });
      if (insertErr) throw insertErr;

      await refreshAll();
    },
    [refreshAll, session?.user?.id]
  );

  const toggleReaction = useCallback(
    async (momentId: string, emoji: string) => {
      if (!supabase || !session?.user?.id) return;
      const { error } = await supabase.from('moment_reactions').upsert(
        { moment_id: momentId, user_id: session.user.id, emoji },
        { onConflict: 'moment_id,user_id' }
      );
      if (error) throw error;
      await refreshAll();
    },
    [refreshAll, session?.user?.id]
  );

  const friends = useMemo(
    () => friendships.filter((f) => f.status === 'accepted'),
    [friendships]
  );

  const incomingRequests = useMemo(
    () =>
      friendships.filter(
        (f) => f.status === 'pending' && f.addressee_id === session?.user?.id
      ),
    [friendships, session?.user?.id]
  );

  const outgoingRequests = useMemo(
    () =>
      friendships.filter(
        (f) => f.status === 'pending' && f.requester_id === session?.user?.id
      ),
    [friendships, session?.user?.id]
  );

  const value = useMemo<SocialContextValue>(
    () => ({
      configured: isSupabaseConfigured,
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
      registerPushToken,
    }),
    [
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
      registerPushToken,
    ]
  );

  return <SocialContext.Provider value={value}>{children}</SocialContext.Provider>;
}

export function useSocial(): SocialContextValue {
  const ctx = useContext(SocialContext);
  if (!ctx) throw new Error('useSocial must be used inside SocialProvider');
  return ctx;
}
