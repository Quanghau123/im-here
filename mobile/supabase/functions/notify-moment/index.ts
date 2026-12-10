// Supabase Edge Function: notify-moment
// Triggered by a Database Webhook on INSERT into public.moments

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

interface MomentRecord {
  id: string;
  sender_id: string;
  caption: string;
  media_type: 'photo' | 'video';
  recipient_ids: string[] | null;
}

Deno.serve(async (req) => {
  try {
    const payload = (await req.json()) as { record?: MomentRecord };
    const record = payload.record;
    if (!record) {
      return new Response(JSON.stringify({ ok: false, error: 'Missing record' }), { status: 400 });
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const admin = createClient(supabaseUrl, serviceRoleKey);

    const { data: sender } = await admin
      .from('profiles')
      .select('display_name, username')
      .eq('id', record.sender_id)
      .single();

    let recipientIds = record.recipient_ids ?? [];
    if (recipientIds.length === 0) {
      const { data: rows } = await admin
        .from('friendships')
        .select('requester_id, addressee_id')
        .eq('status', 'accepted')
        .or(`requester_id.eq.${record.sender_id},addressee_id.eq.${record.sender_id}`);

      recipientIds = (rows ?? []).map((r) =>
        r.requester_id === record.sender_id ? r.addressee_id : r.requester_id
      );
    }

    if (recipientIds.length === 0) {
      return new Response(JSON.stringify({ ok: true, sent: 0 }));
    }

    const { data: targets } = await admin
      .from('profiles')
      .select('expo_push_token')
      .in('id', recipientIds)
      .not('expo_push_token', 'is', null);

    const tokens = (targets ?? [])
      .map((t) => t.expo_push_token as string)
      .filter((t) => t.startsWith('ExponentPushToken[') || t.startsWith('ExpoPushToken['));

    if (tokens.length === 0) {
      return new Response(JSON.stringify({ ok: true, sent: 0 }));
    }

    const senderLabel = sender?.display_name ?? sender?.username ?? 'Bạn bè';
    const body = record.caption?.trim()
      ? record.caption.trim()
      : record.media_type === 'video'
        ? 'Vừa gửi một clip mới cho bạn'
        : 'Vừa gửi một ảnh mới cho bạn';

    const messages = tokens.map((to) => ({
      to,
      sound: 'default',
      title: `${senderLabel} · imin`,
      body,
      data: { momentId: record.id, senderId: record.sender_id },
    }));

    const expoRes = await fetch('https://exp.host/--/api/v2/push/send', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(messages),
    });

    const result = await expoRes.json();
    return new Response(JSON.stringify({ ok: true, sent: tokens.length, result }), {
      headers: { 'Content-Type': 'application/json' },
    });
  } catch (err) {
    return new Response(JSON.stringify({ ok: false, error: String(err) }), { status: 500 });
  }
});
