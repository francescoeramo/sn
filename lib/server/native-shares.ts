import { ApiError, checked, type identityFrom } from './supabase';
import { requireNativeChatContact } from './native-chat-thread';

type Identity = Awaited<ReturnType<typeof identityFrom>>;
type Cursor = { created_at: string; post_id: string };

export async function nativeShares(
  subject: Identity, destination: 'chat' | 'circle', id: string, cursor?: Cursor,
) {
  const { db, user } = subject;
  if (destination === 'chat') await requireNativeChatContact(subject, id);
  else {
    const member = checked(await db.from('circle_members').select('circle_id')
      .eq('circle_id', id).eq('user_id', user.id).eq('status', 'active').maybeSingle());
    if (!member) throw new ApiError('Cerchia non disponibile.', 404);
  }

  let query = db.from('shares').select('id,user_id,target_type,target_id,note,created_at,sender:profiles!shares_user_id_fkey!inner(id)')
    .eq('destination_type', destination)
    .order('created_at', { ascending: false }).order('id', { ascending: false }).limit(41);
  if (destination === 'chat') {
    query = query.or(`and(user_id.eq.${user.id},destination_id.eq.${id}),and(user_id.eq.${id},destination_id.eq.${user.id})`);
  } else query = query.eq('destination_id', id);
  if (cursor) query = query.or(
    `created_at.lt.${cursor.created_at},and(created_at.eq.${cursor.created_at},id.lt.${cursor.post_id})`,
  );

  const rows = checked(await query);
  const page = rows.slice(0, 40);
  const commentIds = page.filter((row) => row.target_type === 'comment').map((row) => row.target_id);
  const comments = commentIds.length
    ? checked(await db.from('comments').select('id,post_id').in('id', commentIds))
    : [];
  const commentPosts = new Map(comments.map((comment) => [comment.id, comment.post_id]));
  const targets = page.map((row) => row.target_type === 'comment'
    ? commentPosts.get(row.target_id) : row.target_id);
  const postIds = [...new Set(targets.filter((id): id is string => Boolean(id)))];
  const posts = postIds.length ? checked(await db.from('posts').select('id').in('id', postIds)
    .eq('kind', 'post').or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`)) : [];
  const visible = new Set(posts.map((post) => post.id));
  const last = page.at(-1);
  return {
    items: page.flatMap((row, index) => {
      const post_id = targets[index];
      return post_id && visible.has(post_id)
        ? [{ id: row.id, user_id: row.user_id, target_type: row.target_type, post_id,
            comment_id: row.target_type === 'comment' ? row.target_id : null,
            note: row.note, created_at: row.created_at }]
        : [];
    }),
    nextCursor: rows.length > 40 && last ? { created_at: last.created_at, post_id: last.id } : null,
  };
}
