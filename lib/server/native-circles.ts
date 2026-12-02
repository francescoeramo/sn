import { ApiError, checked, type identityFrom } from '@/lib/server/supabase';

type Identity = Awaited<ReturnType<typeof identityFrom>>;
type CirclePostCursor = { created_at: string; post_id: string };

export async function nativeCircles({ db, user }: Identity, after?: string) {
  let query = db.from('circle_members').select(
    'circle_id,role,status,circle:circles!inner(id,name,description,archived_at)',
  ).eq('user_id', user.id).order('circle_id').limit(41);
  if (after) query = query.gt('circle_id', after);
  const rows = checked(await query);
  const page = rows.slice(0, 40);
  return {
    items: page.map(({ circle, ...entry }) => ({
      ...entry, circle: Array.isArray(circle) ? circle[0] ?? null : circle,
    })),
    nextCursor: rows.length > 40 ? page.at(-1)?.circle_id ?? null : null,
  };
}

export async function nativeCirclePosts({ db, user }: Identity, id: string, before?: CirclePostCursor) {
  const membership = checked(await db.from('circle_members').select('circle_id')
    .eq('circle_id', id).eq('user_id', user.id).eq('status', 'active').maybeSingle());
  if (!membership) throw new ApiError('Cerchia non disponibile.', 404);

  let query = db.from('circle_posts').select(
    'created_at,post_id,post:posts!inner(id,author_id,body,kind,media_path,media_type,alt,created_at,content_warning,media:post_media(id,media_path,media_type,alt,caption,position),poll:polls(post_id,closes_at,options:poll_options(id,body,position)))',
  ).eq('circle_id', id).eq('post.kind', 'post')
    .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`, { referencedTable: 'post' })
    .order('created_at', { ascending: false }).order('post_id', { ascending: false }).limit(41);
  if (before) query = query.or(
    `created_at.lt.${before.created_at},and(created_at.eq.${before.created_at},post_id.lt.${before.post_id})`,
  );
  const rows = checked(await query);
  const page = rows.slice(0, 40);
  const last = page.at(-1);
  return {
    posts: page.flatMap(({ post }) => Array.isArray(post) ? post : [post]),
    nextCursor: rows.length > 40 && last
      ? { created_at: last.created_at, post_id: last.post_id }
      : null,
  };
}
