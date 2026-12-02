import { ApiError, checked, type identityFrom } from './supabase';

type Identity = Awaited<ReturnType<typeof identityFrom>>;
type Cursor = { created_at: string; post_id: string };

export async function requireNativeChatContact({ db, user }: Identity, other: string) {
  if (other === user.id) throw new ApiError('Conversazione non disponibile.', 404);
  const follows = checked(await db.from('follows').select('follower_id,following_id')
    .eq('accepted', true)
    .or(`and(follower_id.eq.${user.id},following_id.eq.${other}),and(follower_id.eq.${other},following_id.eq.${user.id})`));
  if (!follows.some((row) => row.follower_id === user.id && row.following_id === other) ||
      !follows.some((row) => row.follower_id === other && row.following_id === user.id)) {
    throw new ApiError('Conversazione non disponibile.', 404);
  }
  const visible = checked(await db.from('profiles').select('id').eq('id', other).maybeSingle());
  if (!visible) throw new ApiError('Conversazione non disponibile.', 404);
}

export async function nativeChatThread(subject: Identity, other: string, before?: Cursor) {
  await requireNativeChatContact(subject, other);
  const { db, user } = subject;
  const [a, b] = [user.id, other].sort();
  let query = db.from('messages').select('id,sender_id,recipient_id,created_at,expires_at,encrypted')
    .or(`and(sender_id.eq.${user.id},recipient_id.eq.${other}),and(sender_id.eq.${other},recipient_id.eq.${user.id})`)
    .not('encrypted', 'is', null)
    .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`)
    .order('created_at', { ascending: false }).order('id', { ascending: false }).limit(31);
  if (before) query = query.or(
    `created_at.lt.${before.created_at},and(created_at.eq.${before.created_at},id.lt.${before.post_id})`,
  );
  const [messageResult, deviceResult, settingsResult] = await Promise.all([
    query,
    db.from('chat_devices').select('id,user_id,public_key,label').in('user_id', [user.id, other]).limit(11),
    db.from('chat_settings').select('temporary,duration').eq('member_a', a).eq('member_b', b).maybeSingle(),
  ]);
  const messages = checked(messageResult);
  const devices = checked(deviceResult);
  const settings = checked(settingsResult);
  const page = messages.slice(0, 30);
  const hidden = page.length ? checked(await db.from('hidden_messages').select('message_id')
    .eq('user_id', user.id).in('message_id', page.map((row) => row.id))) : [];
  const hiddenIds = new Set(hidden.map((row) => row.message_id));
  const last = page.at(-1);
  return {
    messages: page.filter((row) => !hiddenIds.has(row.id) && row.encrypted?.context?.retention === 'synced'),
    devices,
    ttl: settings?.temporary ? settings.duration : 0,
    nextCursor: messages.length > 30 && last ? { created_at: last.created_at, post_id: last.id } : null,
  };
}
