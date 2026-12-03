import { ApiError, checked, type identityFrom } from '@/lib/server/supabase';

type Identity = Awaited<ReturnType<typeof identityFrom>>;
type SearchCursor = { created_at: string; post_id: string };

const nativePostFields = 'id,author_id,body,kind,media_path,media_type,alt,created_at,content_warning,author:profiles!posts_author_id_fkey(id,username,display_name,bio),media:post_media(id,media_path,media_type,alt,caption,position),poll:polls(post_id,closes_at,options:poll_options(id,body,position)),circle_links:circle_posts(post_id),collaboration:collaborative_posts(post_id)';

export async function nativePostDetail({ db }: Identity, id: string) {
  const post = checked(await db.from('posts').select(nativePostFields)
    .eq('id', id).eq('kind', 'post')
    .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`).maybeSingle());
  if (!post) throw new ApiError('Post non disponibile.', 404);
  return post;
}

export async function nativeSearch({ db }: Identity, term: string, before?: SearchCursor) {
  if (!term) return { posts: [], nextCursor: null };

  let query = db
    .from('posts')
    .select(nativePostFields)
    .eq('kind', 'post')
    .textSearch('body', term, { config: 'italian', type: 'websearch' })
    .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`)
    .order('created_at', { ascending: false })
    .order('id', { ascending: false })
    .limit(41);
  if (before)
    query = query.or(
      `created_at.lt.${before.created_at},and(created_at.eq.${before.created_at},id.lt.${before.post_id})`,
    );

  const rows = checked(await query);
  const posts = rows.slice(0, 40);
  const last = posts.at(-1);
  return {
    posts,
    nextCursor: rows.length > 40 && last
      ? { created_at: last.created_at, post_id: last.id }
      : null,
  };
}
