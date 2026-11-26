import 'server-only';
import { z } from 'zod';
import { userId } from '@/lib/core/rules';
import { ApiError, checked, type identityFrom } from './supabase';

type Identity = Awaited<ReturnType<typeof identityFrom>>;
export const relationshipInput = z.object({
  target_id: userId,
  action: z.enum(['follow', 'unfollow', 'accept', 'reject', 'block', 'unblock']),
}).strict();

async function visibleTarget({ db }: Identity, target: string) {
  const profile = checked(await db.from('profiles').select('id').eq('id', target).maybeSingle());
  if (!profile) throw new ApiError('Profilo non disponibile.', 404);
}

export async function nativeRelationship(subject: Identity, target: string) {
  const { db, user } = subject;
  const blocks = checked(await db.from('blocks').select('blocked_id')
    .eq('blocker_id', user.id).eq('blocked_id', target));
  if (blocks.length) return { target_id: target, is_self: false, blocked: true, outgoing: 'none', incoming: 'none' };
  await visibleTarget(subject, target);
  const rows = checked(await db.from('follows').select('follower_id,following_id,accepted')
    .or(`and(follower_id.eq.${user.id},following_id.eq.${target}),and(follower_id.eq.${target},following_id.eq.${user.id})`));
  const state = (follower: string, following: string) => {
    const row = rows.find(row => row.follower_id === follower && row.following_id === following);
    return row ? (row.accepted ? 'accepted' : 'pending') : 'none';
  };
  return { target_id: target, is_self: target === user.id, blocked: false,
    outgoing: state(user.id, target), incoming: state(target, user.id) };
}

/** Explicit desired operations; never toggle an existing follow/block. All writes use caller RLS. */
export async function changeNativeRelationship(subject: Identity, input: z.infer<typeof relationshipInput>) {
  const { db, user } = subject;
  const target = input.target_id;
  if (target === user.id) throw new ApiError('Non puoi modificare una relazione con te stesso.', 400);
  if (['follow', 'accept', 'reject'].includes(input.action)) await visibleTarget(subject, target);
  switch (input.action) {
    case 'follow':
      checked(await db.from('follows').upsert({ follower_id: user.id, following_id: target },
        { onConflict: 'follower_id,following_id', ignoreDuplicates: true }));
      break;
    case 'unfollow':
      checked(await db.from('follows').delete().eq('follower_id', user.id).eq('following_id', target));
      break;
    case 'accept':
      checked(await db.from('follows').update({ accepted: true })
        .eq('follower_id', target).eq('following_id', user.id).eq('accepted', false));
      break;
    case 'reject':
      checked(await db.from('follows').delete()
        .eq('follower_id', target).eq('following_id', user.id).eq('accepted', false));
      break;
    case 'block': {
      const state = await nativeRelationship(subject, target);
      if (!state.blocked) checked(await db.from('blocks').upsert({ blocker_id: user.id, blocked_id: target },
        { onConflict: 'blocker_id,blocked_id', ignoreDuplicates: true }));
      break;
    }
    case 'unblock':
      checked(await db.from('blocks').delete().eq('blocker_id', user.id).eq('blocked_id', target));
      break;
  }
  return { ok: true };
}

/** UUID order is deliberate: the existing follow table has no creation timestamp. */
export async function nativeFollowRequests({ db, user }: Identity, before?: string) {
  let query = db.from('follows')
    .select('follower_id,profile:profiles!follows_follower_id_fkey!inner(id,username,display_name,bio)')
    .eq('following_id', user.id).eq('accepted', false)
    .order('follower_id', { ascending: false }).limit(41);
  if (before) query = query.lt('follower_id', before);
  const rows = checked(await query);
  const requests = rows.slice(0, 40);
  return { requests, nextCursor: rows.length > 40 ? requests.at(-1)!.follower_id : null };
}
