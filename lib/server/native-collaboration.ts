import { ApiError, checked, type identityFrom } from '@/lib/server/supabase';

type Identity = Awaited<ReturnType<typeof identityFrom>>;

function firstRelated<T>(value: T | T[] | null): T | null {
  return Array.isArray(value) ? value[0] ?? null : value;
}

export async function nativeAlbumInvitations({ db, user }: Identity, before?: string) {
  let query = db.from('collaborators').select(
    'post_id,inviter:profiles!collaborators_invited_by_fkey(id,username,display_name),post:posts!inner(body,content_warning,album:collaborative_posts!inner(post_id))',
  )
    .eq('user_id', user.id).eq('status', 'invited')
    .order('post_id', { ascending: false }).limit(41);
  if (before) query = query.lt('post_id', before);
  const rows = checked(await query);
  const page = rows.slice(0, 40);
  return {
    items: page.map(({ post_id, inviter, post }) => {
      const parent = firstRelated(post);
      return {
        post_id,
        inviter: firstRelated(inviter),
        preview: parent && !parent.content_warning ? Array.from(parent.body as string).slice(0, 160).join('') : null,
      };
    }),
    nextCursor: rows.length > 40 ? page.at(-1)?.post_id ?? null : null,
  };
}

export async function requireAlbumOwner({ db, user }: Identity, id: string) {
  const owned = checked(await db.from('collaborative_posts').select('post_id')
    .eq('post_id', id).eq('owner_id', user.id).maybeSingle());
  if (!owned) throw new ApiError('Album non disponibile.', 404);
}

export async function nativeAlbumCollaborators(subject: Identity, id: string, before?: string) {
  await requireAlbumOwner(subject, id);
  const { db } = subject;
  let query = db.from('collaborators').select(
    'user_id,status,can_media,profile:profiles!collaborators_user_id_fkey(id,username,display_name)',
  )
    .eq('post_id', id).order('user_id').limit(41);
  if (before) query = query.gt('user_id', before);
  const rows = checked(await query);
  const items = rows.slice(0, 40);
  return {
    items: items.map(({ profile, ...item }) => ({ ...item, profile: firstRelated(profile) })),
    nextCursor: rows.length > 40 ? items.at(-1)?.user_id ?? null : null,
  };
}
