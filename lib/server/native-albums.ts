import { ApiError, checked, type identityFrom } from '@/lib/server/supabase';

type Identity = Awaited<ReturnType<typeof identityFrom>>;
type AlbumCursor = { created_at: string; item_id: string };

export async function nativeAlbum({ db, user }: Identity, id: string, before?: AlbumCursor) {
  const album = checked(
    await db.from('collaborative_posts').select('album_closed_at,owner_id').eq('post_id', id).maybeSingle(),
  );
  if (!album) throw new ApiError('Album non disponibile.', 404);

  const owner = album.owner_id === user.id;
  const closed = album.album_closed_at !== null;
  const membership = !closed && !owner ? checked(
    await db.from('collaborators').select('can_media')
      .eq('post_id', id).eq('user_id', user.id).eq('status', 'active').maybeSingle(),
  ) : null;

  let query = db
    .from('album_items')
    .select('id,media_path,caption,created_at,added_by')
    .eq('post_id', id)
    .order('created_at', { ascending: false })
    .order('id', { ascending: false })
    .limit(41);
  if (before)
    query = query.or(
      `created_at.lt.${before.created_at},and(created_at.eq.${before.created_at},id.lt.${before.item_id})`,
    );

  const rows = checked(await query);
  const items = rows.slice(0, 40);
  const last = items.at(-1);
  return {
    closed,
    canClose: !closed && owner,
    canManage: owner,
    canContribute: !closed && (owner || membership?.can_media === true),
    items: items.map(({ added_by, ...item }) => ({
      ...item, canRemove: owner || added_by === user.id,
    })),
    nextCursor: rows.length > 40 && last
      ? { created_at: last.created_at, item_id: last.id }
      : null,
  };
}
