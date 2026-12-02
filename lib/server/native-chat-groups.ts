import { checked, type identityFrom } from '@/lib/server/supabase';

type Identity = Awaited<ReturnType<typeof identityFrom>>;

export async function nativeChatGroups({ db, user }: Identity, invites: boolean, after?: string) {
  if (invites) {
    let query = db.from('chat_group_invites').select(
      'group_id,inviter:profiles!chat_group_invites_inviter_id_fkey(username,display_name)',
    ).eq('invitee_id', user.id).gt('expires_at', new Date().toISOString())
      .order('group_id').limit(41);
    if (after) query = query.gt('group_id', after);
    const rows = checked(await query);
    const page = rows.slice(0, 40);
    return {
      items: page.map(({ group_id, inviter }) => ({
        id: group_id,
        inviter: Array.isArray(inviter) ? inviter[0] ?? null : inviter,
      })),
      nextCursor: rows.length > 40 ? page.at(-1)?.group_id ?? null : null,
    };
  }

  let query = db.from('chat_group_members').select('group_id,role,group:chat_groups!inner(name)')
    .eq('user_id', user.id).order('group_id').limit(41);
  if (after) query = query.gt('group_id', after);
  const rows = checked(await query);
  const page = rows.slice(0, 40);
  return {
    items: page.map(({ group_id, role, group }) => ({
      id: group_id,
      role,
      group: Array.isArray(group) ? group[0] ?? null : group,
    })),
    nextCursor: rows.length > 40 ? page.at(-1)?.group_id ?? null : null,
  };
}
