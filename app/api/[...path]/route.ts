import { nativeShares } from '@/lib/server/native-shares';
import { markNativeChatRead, nativeChatThread, requireNativeChatContact } from '@/lib/server/native-chat-thread';
import { registerNativeChatDevice } from '@/lib/server/native-chat-device';
import { nativeChatGroups } from '@/lib/server/native-chat-groups';
import { nativeCircles, nativeCirclePosts } from '@/lib/server/native-circles';
import { nativeAvatar, setNativeAvatar, removeNativeAvatar } from '@/lib/server/native-avatar';
import { nativeAlbumCollaborators, nativeAlbumInvitations, requireAlbumOwner } from '@/lib/server/native-collaboration';
import { nativeAlbum } from '@/lib/server/native-albums';
import { nativePostDetail, nativeSearch } from '@/lib/server/native-search';
import { nativePoll } from '@/lib/server/native-polls';
import { nativeRelationship, changeNativeRelationship, nativeFollowRequests, relationshipInput } from '@/lib/server/native-relationships';
import { nativeStoriesPage, nativeStoryFor, nativeStoryViewers } from '@/lib/server/native-stories';
import { nativeFeedSnapshot } from '@/lib/server/native-feed';
import { syncChat } from '@/lib/server/chat';
import {
  acknowledgeChatGroupMessage,
  chatGroupDevices,
  chatGroupMessages,
  chatGroupsState,
  mutateChatGroup,
  sendChatGroupMessage,
} from '@/lib/server/groups';
import { NextRequest, NextResponse } from 'next/server';
import { z } from 'zod';
import { createHmac, timingSafeEqual } from 'node:crypto';
import { BodyTooLarge, readLimited } from '@/lib/core/http';
import {
  loginCredentials,
  signupCredentials,
  LIMITS,
  fileKind,
  chatFileKind,
  chatSettingsInput,
  deleteMessageInput,
  userId,
  publicDeviceInput,
  encryptedMessageInput,
  savedCursorInput,
  postCursorInput,
  passwordResetRequest,
  passwordUpdate,
  mentionPreferenceInput,
  mfaAction,
  nativeRefreshInput,
  nativeMfaInput,
  postInput,
  profileTextInput,
  commentInput,
  bookmarkInput,
  albumItemInput,
  albumItemIdInput,
  circleResponseInput,
  collaboratorInput,
  collaborationResponseInput,
  reactionInput,
  storyViewInput,
  shareInput,
} from '@/lib/core/rules';
import {
  database,
  identity,
  identityFrom,
  activeAccount,
  activeAccountForToken,
  requireBearer,
  checked,
  adminDatabase,
  ApiError,
} from '@/lib/server/supabase';
import {
  signInWithPassword,
  nativeAuthClient,
  refreshNativeSession,
  verifyNativeMfa,
  revokeNativeSession,
  isNativeAuthRoute,
} from '@/lib/server/auth';
import { snapshot, mutate, exportData, deleteAccount, savedPage, setBookmark } from '@/lib/server/social';
import { processFederationQueue } from '@/lib/server/federation-delivery';

export const runtime = 'nodejs';
export const dynamic = 'force-dynamic';
export const maxDuration = 60;
type Context = { params: Promise<{ path: string[] }> };
const json = (data: unknown, status = 200) =>
  NextResponse.json(data, {
    status,
    headers: { 'Cache-Control': 'private, no-store', Pragma: 'no-cache' },
  });
function errorResponse(error: unknown) {
  if (error instanceof BodyTooLarge) return json({ error: 'Richiesta troppo grande.' }, 413);
  if (error instanceof ApiError)
    return json(
      error.code ? { error: error.message, code: error.code } : { error: error.message },
      error.status,
    );
  if (error instanceof z.ZodError)
    return json({ error: 'Controlla i campi: un valore non è valido.' }, 400);
  return json({ error: 'Il servizio non risponde. Riprova tra poco.' }, 500);
}
async function body(request: NextRequest, limit = 24000) {
  if (!request.headers.get('content-type')?.startsWith('application/json'))
    throw new ApiError('Formato non valido.', 415);
  const text = new TextDecoder().decode(await readLimited(request, limit));
  try {
    return JSON.parse(text);
  } catch {
    throw new ApiError('Richiesta non valida.');
  }
}
function sameOrigin(request: NextRequest) {
  const expected = process.env.APP_ORIGIN;
  if (!expected || request.headers.get('origin') !== new URL(expected).origin)
    throw new ApiError('Origine non autorizzata.', 403);
}
async function enforceAuthRate(email: string, bucket: 'login' | 'signup' | 'recover') {
  const secret = process.env.SUPABASE_SECRET_KEY;
  if (!secret) throw new ApiError('Protezione accessi non configurata.', 503);
  const limits = {
    login: { max: 8, window: 900 },
    signup: { max: 4, window: 3600 },
    recover: { max: 3, window: 3600 },
  } as const;
  const rateKey = createHmac('sha256', secret).update(email.trim().toLowerCase()).digest('hex');
  const allowed = checked(
    await adminDatabase().rpc('consume_auth_rate', {
      rate_key: rateKey,
      rate_bucket: bucket,
      max_hits: limits[bucket].max,
      window_seconds: limits[bucket].window,
    }),
  );
  if (!allowed) throw new ApiError('Troppi tentativi. Riprova più tardi.', 429);
}
async function mfaState() {
  const { db } = await activeAccount();
  const factors = checked(await db.auth.mfa.listFactors());
  const assurance = checked(await db.auth.mfa.getAuthenticatorAssuranceLevel());
  return {
    factors: factors.totp
      .filter((factor) => factor.status === 'verified')
      .map(({ id, friendly_name, created_at }) => ({ id, friendly_name, created_at })),
    currentLevel: assurance.currentLevel,
    nextLevel: assurance.nextLevel,
    mfaRequired: assurance.nextLevel === 'aal2' && assurance.currentLevel !== 'aal2',
  };
}
// Native endpoints are selected by path (not by a client header), keep the login rate limit,
// and never fall back to cookies. They are exempt from the web same-origin requirement
// because they carry no ambient credentials and emit no CORS headers.
async function nativeAuth(route: string, request: NextRequest) {
  if (route === 'native/auth/login') {
    const data = loginCredentials.parse(await body(request));
    await enforceAuthRate(data.email, 'login');
    const result = await signInWithPassword(nativeAuthClient(), data.email, data.password);
    if (result.mfaRequired)
      return json({ mfa_required: true, factor_id: result.factorId, ...result.session });
    return json(result.session);
  }
  if (route === 'native/auth/refresh') {
    const data = nativeRefreshInput.parse(await body(request));
    return json(await refreshNativeSession(data.refresh_token));
  }
  if (route === 'native/auth/logout') {
    await revokeNativeSession(requireBearer(request));
    return json({ ok: true });
  }
  const token = requireBearer(request);
  const data = nativeMfaInput.parse(await body(request));
  await activeAccountForToken(token);
  return json(await verifyNativeMfa(token, data.factor_id, data.code));
}
const nativeVoteInput = z.strictObject({ post_id: userId, option_id: userId });
const nativeReactionInput = reactionInput.pick({ emoji: true }).extend({ post_id: userId }).strict();
const nativeCommentInput = commentInput.pick({ post_id: true, body: true, parent_id: true }).strict();

async function requireNativePost({ db }: Awaited<ReturnType<typeof identityFrom>>, id: string) {
  const post = checked(
    await db.from('posts').select('id').eq('id', id).eq('kind', 'post').maybeSingle(),
  );
  if (!post) throw new ApiError('Post non disponibile.', 404);
}

export async function GET(request: NextRequest, { params }: Context) {
  try {
    const route = (await params).path.join('/');
    const nativeReader = request.headers.has('authorization');
    if (route === 'auth/mfa') return json(await mfaState());
    if (route === 'auth/sessions') {
      const { db } = await identity();
      return json(checked(await db.rpc('my_sessions')));
    }
    if (route === 'native/mention-preference') {
      requireBearer(request);
      const { db, user } = await identityFrom(request);
      const preference = checked(await db.from('mention_preferences')
        .select('mentions_enabled').eq('user_id', user.id).maybeSingle());
      return json({ enabled: preference?.mentions_enabled ?? true });
    }
    if (route === 'native/blocks') {
      requireBearer(request);
      const { db, user } = await identityFrom(request);
      const raw = request.nextUrl.searchParams.get('after');
      let query = db.from('blocks').select('blocked_id').eq('blocker_id', user.id)
        .order('blocked_id').limit(41);
      if (raw !== null) query = query.gt('blocked_id', userId.parse(raw));
      const rows = checked(await query);
      const items = rows.slice(0, 40).map(({ blocked_id }) => blocked_id);
      return json({ items, nextCursor: rows.length > 40 ? items.at(-1) : null });
    }
    if (route === 'native/contacts') {
      requireBearer(request);
      const { db, user } = await identityFrom(request);
      const raw = request.nextUrl.searchParams.get('after');
      let query = db.from('profiles').select(
        'id,username,display_name,bio,outgoing:follows!follows_follower_id_fkey!inner(following_id),incoming:follows!follows_following_id_fkey!inner(follower_id)',
      ).eq('outgoing.following_id', user.id).eq('outgoing.accepted', true)
        .eq('incoming.follower_id', user.id).eq('incoming.accepted', true)
        .order('id').limit(41);
      if (raw !== null) query = query.gt('id', userId.parse(raw));
      const rows = checked(await query);
      const items = rows.slice(0, 40).map(({ id, username, display_name, bio }) => ({ id, username, display_name, bio }));
      return json({ items, nextCursor: rows.length > 40 ? items.at(-1)?.id : null });
    }
    if (route === 'native/shares') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const parameters = request.nextUrl.searchParams;
      const destination = shareInput.shape.destination_type.parse(parameters.get('destination'));
      const id = userId.parse(parameters.get('id'));
      const before = parameters.get('before');
      const share = parameters.get('share_id');
      const cursor = before !== null || share !== null
        ? postCursorInput.parse({ created_at: before, post_id: share }) : undefined;
      return json(await nativeShares(subject, destination, id, cursor));
    }
    if (route === 'native/chat/group') {
      requireBearer(request);
      const { db, user } = await identityFrom(request);
      const id = userId.parse(request.nextUrl.searchParams.get('id'));
      const membership = checked(await db.from('chat_group_members').select('group_id')
        .eq('group_id', id).eq('user_id', user.id).maybeSingle());
      if (!membership) throw new ApiError('Gruppo non disponibile.', 404);
      const group = checked(await db.from('chat_groups').select('name').eq('id', id).maybeSingle());
      if (!group) throw new ApiError('Gruppo non disponibile.', 404);
      return json(group);
    }
    if (route === 'native/event') {
      requireBearer(request);
      const { db } = await identityFrom(request);
      const id = userId.parse(request.nextUrl.searchParams.get('id'));
      const event = checked(await db.from('events')
        .select('id,title,description,location,starts_at,ends_at,cancelled_at').eq('id', id).maybeSingle());
      if (!event) throw new ApiError('Evento non disponibile.', 404);
      return json(event);
    }
    if (route === 'native/notifications') {
      requireBearer(request);
      const { db, user } = await identityFrom(request);
      const before = request.nextUrl.searchParams.get('before');
      const id = request.nextUrl.searchParams.get('id');
      const cursor = before !== null || id !== null
        ? postCursorInput.parse({ created_at: before, post_id: id })
        : undefined;
      let query = db.from('notifications')
        .select('id,kind,read,created_at,actor:profiles!notifications_actor_id_fkey(id,display_name,username),post:posts!notifications_post_id_fkey(id),event:events!notifications_event_id_fkey(id),group:chat_groups!notifications_group_id_fkey(id)')
        .eq('user_id', user.id).eq('post.kind', 'post').order('created_at', { ascending: false })
        .order('id', { ascending: false }).limit(41);
      if (cursor) query = query.or(
        `created_at.lt.${cursor.created_at},and(created_at.eq.${cursor.created_at},id.lt.${cursor.post_id})`,
      );
      const rows = checked(await query);
      const items = rows.slice(0, 40);
      const last = items.at(-1);
      return json({ items, nextCursor: rows.length > 40 && last
        ? { created_at: last.created_at, id: last.id } : null });
    }
    if (route === 'native/chat/thread') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const other = userId.parse(request.nextUrl.searchParams.get('user'));
      const before = request.nextUrl.searchParams.get('before');
      const id = request.nextUrl.searchParams.get('post_id');
      const cursor = before !== null || id !== null
        ? postCursorInput.parse({ created_at: before, post_id: id })
        : undefined;
      return json(await nativeChatThread(subject, other, cursor));
    }
    if (route === 'native/chat/groups') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const kind = z.enum(['groups', 'invites']).parse(request.nextUrl.searchParams.get('kind') ?? 'groups');
      const raw = request.nextUrl.searchParams.get('after');
      return json(await nativeChatGroups(subject, kind === 'invites', raw === null ? undefined : userId.parse(raw)));
    }
    if (route === 'native/circles' || route === 'native/circles/posts') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const before = request.nextUrl.searchParams.get('before');
      if (route === 'native/circles') {
        return json(await nativeCircles(subject, before === null ? undefined : userId.parse(before)));
      }
      const id = userId.parse(request.nextUrl.searchParams.get('id'));
      const postId = request.nextUrl.searchParams.get('post_id');
      const cursor =
        before !== null || postId !== null
          ? postCursorInput.parse({ created_at: before, post_id: postId })
          : undefined;
      return json(await nativeCirclePosts(subject, id, cursor));
    }
    if (route === 'native/avatar') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const id = userId.parse(request.nextUrl.searchParams.get('id'));
      return await nativeAvatar(subject, id);
    }
    if (route === 'native/relationship') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const target = userId.parse(request.nextUrl.searchParams.get('id'));
      return json(await nativeRelationship(subject, target));
    }
    if (route === 'native/requests') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const raw = request.nextUrl.searchParams.get('before');
      const before = raw === null ? undefined : userId.parse(raw);
      return json(await nativeFollowRequests(subject, before));
    }
    if (route === 'native/person') {
      requireBearer(request);
      const { db } = await identityFrom(request);
      const target = userId.parse(request.nextUrl.searchParams.get('id'));
      const profile = checked(
        await db
          .from('profiles')
          .select('id,username,display_name,bio,is_private')
          .eq('id', target)
          .maybeSingle(),
      );
      if (!profile) throw new ApiError('Profilo non disponibile.', 404);
      return json(profile);
    }
    if (route === 'native/profile') {
      requireBearer(request);
      const { db, user } = await identityFrom(request);
      return json(
        checked(
          await db
            .from('profiles')
            .select('id,username,display_name,bio')
            .eq('id', user.id)
            .single(),
        ),
      );
    }
    if (route === 'native/story') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const id = userId.parse(request.nextUrl.searchParams.get('story_id'));
      await nativeStoryFor(subject, id);
      return json({ ok: true });
    }
    if (route === 'native/story/viewers') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const search = request.nextUrl.searchParams;
      const id = userId.parse(search.get('story_id'));
      const before = search.get('before');
      const viewer = search.get('viewer_id');
      const cursor = before !== null || viewer !== null
        ? postCursorInput.parse({ created_at: before, post_id: viewer }) : undefined;
      return json(await nativeStoryViewers(subject, id, cursor));
    }
    if (route === 'native/stories') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const before = request.nextUrl.searchParams.get('before');
      const postId = request.nextUrl.searchParams.get('post_id');
      const cursor =
        before !== null || postId !== null
          ? postCursorInput.parse({ created_at: before, post_id: postId })
          : undefined;
      return json(await nativeStoriesPage(subject, cursor));
    }
    if (route === 'native/album-invitations' || route === 'native/post/album/collaborators') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const raw = request.nextUrl.searchParams.get('before');
      const before = raw === null ? undefined : userId.parse(raw);
      if (route === 'native/album-invitations') return json(await nativeAlbumInvitations(subject, before));
      const id = userId.parse(request.nextUrl.searchParams.get('id'));
      return json(await nativeAlbumCollaborators(subject, id, before));
    }
    if (route === 'native/post/detail') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const id = userId.parse(request.nextUrl.searchParams.get('id'));
      return json(await nativePostDetail(subject, id));
    }
    if (route === 'native/post/album') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const id = userId.parse(request.nextUrl.searchParams.get('id'));
      const before = request.nextUrl.searchParams.get('before');
      const itemId = request.nextUrl.searchParams.get('item_id');
      const cursor =
        before !== null || itemId !== null
          ? z.object({ created_at: z.iso.datetime({ offset: true }), item_id: userId })
              .parse({ created_at: before, item_id: itemId })
          : undefined;
      return json(await nativeAlbum(subject, id, cursor));
    }
    if (route === 'native/post/poll') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const id = userId.parse(request.nextUrl.searchParams.get('id'));
      return json(await nativePoll(subject, id));
    }
    if (route === 'native/post/reaction') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const id = userId.parse(request.nextUrl.searchParams.get('id'));
      await requireNativePost(subject, id);
      const reaction = checked(
        await subject.db.from('reactions').select('emoji')
          .eq('user_id', subject.user.id).eq('target_type', 'post').eq('target_id', id).maybeSingle(),
      );
      return json({ emoji: reaction?.emoji ?? null });
    }
    if (route === 'native/post/comments') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const id = userId.parse(request.nextUrl.searchParams.get('id'));
      const before = request.nextUrl.searchParams.get('before');
      const commentId = request.nextUrl.searchParams.get('comment_id');
      const cursor =
        before !== null || commentId !== null
          ? postCursorInput.parse({ created_at: before, post_id: commentId })
          : undefined;
      await requireNativePost(subject, id);
      let query = subject.db
        .from('comments')
        .select('id,author_id,body,created_at,parent_id')
        .eq('post_id', id)
        .order('created_at', { ascending: false })
        .order('id', { ascending: false })
        .limit(41);
      if (cursor)
        query = query.or(
          `created_at.lt.${cursor.created_at},and(created_at.eq.${cursor.created_at},id.lt.${cursor.post_id})`,
        );
      const rows = checked(await query);
      const page = rows.slice(0, 40);
      const parentIds = [...new Set(page.flatMap((row) => row.parent_id ? [row.parent_id] : []))];
      const parents = parentIds.length
        ? checked(await subject.db.from('comments').select('id,body').eq('post_id', id).in('id', parentIds))
        : [];
      const parentsById = new Map(parents.map(({ id, body }) => [id, { id, body }]));
      const comments = page.map(({ parent_id, ...row }) => ({
        ...row,
        parent: parentsById.get(parent_id) ?? null,
      }));
      const last = comments.at(-1);
      return json({
        comments,
        nextCursor:
          rows.length > 40 && last ? { created_at: last.created_at, comment_id: last.id } : null,
      });
    }
    if (route === 'native/bootstrap') {
      requireBearer(request);
      return json(await nativeFeedSnapshot(await identityFrom(request)));
    }
    if (route === 'bootstrap')
      return json(
        await snapshot(
          await identityFrom(request),
          request.nextUrl.searchParams.get('home') === '1',
        ),
      );
    if (route === 'profile/posts' || route === 'native/person/posts') {
      const visiting = route === 'native/person/posts';
      if (visiting) requireBearer(request);
      const { db, user } = await identityFrom(request);
      const target = visiting ? userId.parse(request.nextUrl.searchParams.get('id')) : user.id;
      // Check the profile on every page; blocked/deactivated profiles share a 404.
      if (visiting) {
        const profile = checked(
          await db.from('profiles').select('id').eq('id', target).maybeSingle(),
        );
        if (!profile) throw new ApiError('Profilo non disponibile.', 404);
      }
      const before = request.nextUrl.searchParams.get('before');
      const postId = request.nextUrl.searchParams.get('post_id');
      const cursor =
        before !== null || postId !== null
          ? postCursorInput.parse({ created_at: before, post_id: postId })
          : undefined;
      let query = (nativeReader
        ? db.from('posts').select('*, media:post_media(*), poll:polls(post_id,closes_at,options:poll_options(id,body,position)), circle_links:circle_posts(post_id), collaboration:collaborative_posts(post_id)')
        : db.from('posts').select('*, media:post_media(*), poll:polls(post_id,closes_at,options:poll_options(id,body,position)), circle_links:circle_posts(post_id)')
      )
        .eq('author_id', target)
        .eq('kind', 'post')
        .is('circle_links', null)
        .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`)
        .order('created_at', { ascending: false })
        .order('id', { ascending: false })
        .limit(41);
      if (cursor)
        query = query.or(
          `created_at.lt.${cursor.created_at},and(created_at.eq.${cursor.created_at},id.lt.${cursor.post_id})`,
        );
      const rows = checked(await query);
      const posts = rows.slice(0, 40);
      const last = posts.at(-1);
      return json({
        posts,
        nextCursor:
          rows.length > 40 && last ? { created_at: last.created_at, post_id: last.id } : null,
      });
    }
    if (route === 'profile/connections') {
      const { db } = await identity();
      const target = userId.parse(request.nextUrl.searchParams.get('id'));
      return json(checked(await db.rpc('profile_connections', { target })));
    }
    if (route === 'saved' || route === 'native/saved') {
      const native = route === 'native/saved';
      if (native) requireBearer(request);
      const before = request.nextUrl.searchParams.get('before');
      const postId = request.nextUrl.searchParams.get('post_id');
      const cursor =
        before !== null || postId !== null
          ? savedCursorInput.parse({ created_at: before, post_id: postId })
          : undefined;
      if (native) return json(await savedPage(cursor, await identityFrom(request)));
      return json(await savedPage(cursor));
    }
    if (route === 'posts') {
      const { db } = await identityFrom(request);
      const before = z.iso
        .datetime({ offset: true })
        .parse(request.nextUrl.searchParams.get('before'));
      const postId = request.nextUrl.searchParams.get('post_id');
      const cursor =
        postId === null
          ? undefined
          : postCursorInput.parse({ created_at: before, post_id: postId });
      let query = (nativeReader
        ? db.from('posts').select('*, media:post_media(*), notes:community_notes(*), poll:polls(*,options:poll_options(*)), circle_links:circle_posts(post_id), collaboration:collaborative_posts(post_id)')
        : db.from('posts').select('*, media:post_media(*), notes:community_notes(*), poll:polls(*,options:poll_options(*)), circle_links:circle_posts(post_id)')
      )
        .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`)
        .order('created_at', { ascending: false })
        .order('id', { ascending: false })
        .limit(40);
      query = cursor
        ? query.or(
            `created_at.lt.${cursor.created_at},and(created_at.eq.${cursor.created_at},id.lt.${cursor.post_id})`,
          )
        : query.lt('created_at', before);
      const posts = checked(await query);
      return json({
        posts,
        nextCursor: posts.length === 40 ? posts.at(-1).created_at : null,
        nextPostId: posts.length === 40 ? posts.at(-1).id : null,
      });
    }
    if (route === 'native/search') {
      requireBearer(request);
      const subject = await identityFrom(request);
      const term = z.string().trim().max(100).parse(request.nextUrl.searchParams.get('q') ?? '');
      const before = request.nextUrl.searchParams.get('before');
      const postId = request.nextUrl.searchParams.get('post_id');
      const cursor =
        before !== null || postId !== null
          ? postCursorInput.parse({ created_at: before, post_id: postId })
          : undefined;
      return json(await nativeSearch(subject, term, cursor));
    }
    if (route === 'search') {
      const { db } = await identity();
      const term = z
        .string()
        .trim()
        .max(100)
        .parse(request.nextUrl.searchParams.get('q') ?? '');
      if (!term) return json([]);
      return json(
        checked(
          await db
            .from('posts')
            .select(
              '*, media:post_media(*), notes:community_notes(*), poll:polls(*,options:poll_options(*))',
            )
            .textSearch('body', term, { config: 'italian', type: 'websearch' })
            .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`)
            .order('created_at', { ascending: false })
            .limit(40),
        ),
      );
    }
    if (route === 'export')
      return new NextResponse(JSON.stringify(await exportData(), null, 2), {
        headers: {
          'Content-Type': 'application/json',
          'Content-Disposition': 'attachment; filename="sn-dati.json"',
          'Cache-Control': 'private, no-store',
        },
      });
    if (route === 'media') {
      const path = z
        .string()
        .regex(/^[0-9a-f-]{36}\/[0-9a-f-]{36}$/)
        .parse(request.nextUrl.searchParams.get('path'));
      const { db } = await identityFrom(request);
      const blob = checked(await db.storage.from('media').download(path));
      return new NextResponse(blob, {
        headers: {
          'Content-Type': blob.type,
          'Content-Length': String(blob.size),
          'Cache-Control': 'private, no-store',
          'X-Content-Type-Options': 'nosniff',
        },
      });
    }
    if (route === 'chat/sync')
      return json(await syncChat(userId.parse(request.nextUrl.searchParams.get('user'))));
    if (route === 'chat/devices') {
      const { db, user } = await identity();
      const other = userId.parse(request.nextUrl.searchParams.get('user'));
      return json(
        checked(
          await db
            .from('chat_devices')
            .select('id,user_id,public_key,label')
            .in('user_id', [user.id, other]),
        ),
      );
    }
    if (route === 'chat/groups') return json(await chatGroupsState());
    if (route === 'chat/groups/devices')
      return json(await chatGroupDevices(request.nextUrl.searchParams.get('group')));
    if (route === 'chat/groups/messages')
      return json(await chatGroupMessages(request.nextUrl.searchParams.get('group')));
    if (route === 'messages/overview') {
      const { db } = await identity();
      const [messages, shares] = await Promise.all([
        db
          .from('messages')
          .select('*')
          .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`)
          .order('created_at', { ascending: false })
          .limit(100),
        db.from('shares').select('*').order('created_at', { ascending: false }).limit(500),
      ]);
      return json({ messages: checked(messages), shares: checked(shares) });
    }
    if (route === 'messages') {
      const { db, user } = await identity();
      const other = userId.parse(request.nextUrl.searchParams.get('user'));
      let q = db
        .from('messages')
        .select('*')
        .or(
          `and(sender_id.eq.${user.id},recipient_id.eq.${other}),and(sender_id.eq.${other},recipient_id.eq.${user.id})`,
        )
        .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`)
        .order('created_at', { ascending: false })
        .limit(50);
      const before = request.nextUrl.searchParams.get('before');
      if (before) q = q.lt('created_at', z.iso.datetime({ offset: true }).parse(before));
      return json(checked(await q));
    }
    return json({ error: 'Endpoint non trovato.' }, 404);
  } catch (error) {
    return errorResponse(error);
  }
}

export async function POST(request: NextRequest, { params }: Context) {
  try {
    const route = (await params).path.join('/');
    if (isNativeAuthRoute(route)) return await nativeAuth(route, request);
    // Narrow native write allowlist. Require a bearer before identityFrom so there
    // is no cookie fallback; all web mutations retain their Origin check.
    const nativeWrite =
      route === 'native/mention-preference' ||
      route === 'native/notifications' ||
      route === 'native/shares' ||
      route === 'native/relationship' ||
      route === 'native/saved' ||
      route === 'native/album-invitations' ||
      route === 'native/post/album/collaborators' ||
      route === 'native/post/album/close' ||
      route === 'native/post/album/add' ||
      route === 'native/post/album/remove' ||
      route === 'native/post/poll' ||
      route === 'native/post/reaction' ||
      route === 'native/post/comments' ||
      route === 'native/profile' ||
      route === 'native/chat/device' ||
      route === 'native/chat/thread' ||
      route === 'native/chat/settings' ||
      route === 'native/chat/delete' ||
      route === 'native/chat/receipts' ||
      route === 'native/chat/groups' ||
      route === 'native/circles' ||
      route === 'native/avatar' ||
      route === 'native/avatar/remove' ||
      route === 'native/post' ||
      route === 'native/story' ||
      route === 'native/story/view' ||
      route === 'native/upload';
    if (nativeWrite) requireBearer(request);
    else sameOrigin(request);
    const nativeIdentity = nativeWrite ? await identityFrom(request) : undefined;
    if (route === 'native/shares') {
      const value = shareInput.strict().parse(await body(request));
      const subject = nativeIdentity!;
      let postId = value.target_id;
      if (value.target_type === 'comment') {
        const comment = checked(await subject.db.from('comments').select('post_id')
          .eq('id', value.target_id).maybeSingle());
        if (!comment) throw new ApiError('Commento non disponibile.', 404);
        postId = comment.post_id;
      }
      await requireNativePost(subject, postId);
      return json(await mutate({ type: 'share', ...value }, false, subject));
    }
    if (route === 'native/notifications') {
      const { id } = z.strictObject({ id: userId }).parse(await body(request));
      const { db, user } = nativeIdentity!;
      checked(await db.from('notifications').update({ read: true }).eq('user_id', user.id).eq('id', id));
      return json({ ok: true });
    }
    if (route === 'native/mention-preference') {
      const value = mentionPreferenceInput.strict().parse(await body(request));
      return json(await mutate({ type: 'mention-preference', ...value }, false, nativeIdentity));
    }
    if (route === 'native/chat/receipts') {
      const value = z.strictObject({
        user_id: userId,
        receipts: z.array(z.strictObject({ id: userId, revision: z.number().int().nonnegative() })).min(1).max(30),
      }).parse(await body(request));
      await markNativeChatRead(nativeIdentity!, value.user_id, value.receipts);
      return json({ ok: true });
    }
    if (route === 'native/chat/settings') {
      const value = chatSettingsInput.strict().parse(await body(request));
      await requireNativeChatContact(nativeIdentity!, value.user_id);
      return json(await mutate({ type: 'chat-settings', ...value }, false, nativeIdentity));
    }
    if (route === 'native/chat/delete') {
      const value = deleteMessageInput.extend({ user_id: userId }).strict().parse(await body(request));
      const subject = nativeIdentity!;
      await requireNativeChatContact(subject, value.user_id);
      const state = checked(await subject.db.from('message_states').select('id')
        .eq('id', value.message_id).eq('retention', 'synced')
        .or(`and(sender_id.eq.${subject.user.id},recipient_id.eq.${value.user_id}),and(sender_id.eq.${value.user_id},recipient_id.eq.${subject.user.id})`)
        .maybeSingle());
      if (!state) throw new ApiError('Messaggio non disponibile.', 404);
      return json(await mutate({ type: 'delete-message', ...value }, false, subject));
    }
    if (route === 'native/chat/thread') {
      const value = encryptedMessageInput.extend({ media_path: z.templateLiteral([userId, "/", userId]).optional() }).strict().parse(await body(request));
      const { context } = value.encrypted;
      if (context.id !== value.id || context.sender_id !== nativeIdentity!.user.id ||
          context.recipient_id !== value.user_id || context.retention !== 'synced' ||
          (value.media_path && !value.media_path.startsWith(`${nativeIdentity!.user.id}/`))) {
        throw new ApiError('Contesto cifrato non valido.', 400);
      }
      await requireNativeChatContact(nativeIdentity!, value.user_id);
      return json(await mutate({ type: 'message', ...value }, false, nativeIdentity));
    }
    if (route === 'native/chat/device') {
      await registerNativeChatDevice(nativeIdentity!, await body(request));
      return json({ ok: true });
    }
    if (route === 'native/chat/groups') {
      const value = z.discriminatedUnion('action', [
        z.strictObject({ action: z.literal('create'), name: z.string().trim().min(1).max(60) }),
        z.strictObject({ action: z.literal('respond'), groupId: userId, accept: z.boolean() }),
      ]).parse(await body(request));
      const { db } = nativeIdentity!;
      if (value.action === 'create') {
        checked(await db.rpc('create_chat_group', { group_name: value.name }));
      } else {
        checked(await db.rpc('respond_chat_group_invite', {
          target_group: value.groupId, accept_invite: value.accept,
        }));
      }
      return json({ ok: true });
    }
    if (route === 'native/circles') {
      const value = circleResponseInput.strict().parse(await body(request));
      return json(await mutate({ type: 'respond-circle', ...value }, false, nativeIdentity));
    }
    if (route === 'native/avatar') {
      await setNativeAvatar(nativeIdentity!, request);
      return json({ ok: true });
    }
    if (route === 'native/avatar/remove') {
      await removeNativeAvatar(nativeIdentity!);
      return json({ ok: true });
    }
    if (route === 'native/relationship') {
      const value = relationshipInput.parse(await body(request));
      return json(await changeNativeRelationship(nativeIdentity!, value));
    }
    if (route === 'native/profile') {
      const value = profileTextInput.strict().parse(await body(request));
      const { db, user } = nativeIdentity!;
      return json(
        checked(
          await db
            .from('profiles')
            .update(value)
            .eq('id', user.id)
            .select('id,username,display_name,bio')
            .single(),
        ),
      );
    }
    if (route === 'native/saved') {
      const value = bookmarkInput.strict().parse(await body(request));
      if (value.saved) await requireNativePost(nativeIdentity!, value.post_id);
      await setBookmark(nativeIdentity!, value);
      return json({ ok: true });
    }
    if (route === 'native/album-invitations') {
      const value = collaborationResponseInput.strict().parse(await body(request));
      checked(await nativeIdentity!.db.rpc('respond_to_album_invitation', {
        target_post: value.post_id, accept_invite: value.accept,
      }));
      return json({ ok: true });
    }
    if (route === 'native/post/album/collaborators') {
      const value = z.discriminatedUnion('type', [
        collaboratorInput.extend({ type: z.literal('invite-collaborator') }).strict(),
        collaboratorInput.extend({ type: z.literal('remove-collaborator') }).strict(),
        collaboratorInput.extend({ type: z.literal('set-collaborator-permission'), can_media: z.boolean() }).strict(),
      ]).parse(await body(request));
      await requireAlbumOwner(nativeIdentity!, value.post_id);
      if (value.type === 'set-collaborator-permission') {
        checked(await nativeIdentity!.db.rpc('set_album_media_permission', {
          target_post: value.post_id, other: value.user_id, allow_media: value.can_media,
        }));
        return json({ ok: true });
      }
      return json(await mutate(value, false, nativeIdentity));
    }
    if (route === 'native/post/album/add') {
      const value = albumItemInput.extend({ media_path: z.string().min(1).max(1024) }).strict()
        .parse(await body(request));
      return json(await mutate({ type: 'add-album-item', ...value }, false, nativeIdentity));
    }
    if (route === 'native/post/album/remove') {
      const value = albumItemIdInput.strict().parse(await body(request));
      return json(await mutate({ type: 'remove-album-item', ...value }, false, nativeIdentity));
    }
    if (route === 'native/post/album/close') {
      const { post_id } = z.strictObject({ post_id: userId }).parse(await body(request));
      return json(await mutate({ type: 'close-album', post_id }, false, nativeIdentity));
    }
    if (route === 'native/post/poll') {
      const value = nativeVoteInput.parse(await body(request));
      return json(await mutate({
        type: 'vote-poll', poll_id: value.post_id, option_id: value.option_id,
      }, false, nativeIdentity));
    }
    if (route === 'native/post/reaction') {
      const value = nativeReactionInput.parse(await body(request));
      await requireNativePost(nativeIdentity!, value.post_id);
      return json(await mutate({
        type: 'react', target_type: 'post', target_id: value.post_id, emoji: value.emoji,
      }, false, nativeIdentity));
    }
    if (route === 'native/post/comments') {
      const value = nativeCommentInput.parse(await body(request));
      await requireNativePost(nativeIdentity!, value.post_id);
      return json(await mutate({ type: 'comment', ...value }, false, nativeIdentity));
    }
    if (route === 'native/story/view') {
      const value = storyViewInput.parse(await body(request));
      const story = await nativeStoryFor(nativeIdentity!, value.story_id);
      if (story.author_id === nativeIdentity!.user.id) return json({ ok: true });
      return json(await mutate({ type: 'view-story', story_id: value.story_id }, false, nativeIdentity));
    }
    if (route === 'native/story') {
      const value = postInput.parse(await body(request));
      if (
        value.kind !== 'story' || !value.media_path || value.media?.length ||
        value.circle_ids?.length || value.poll
      )
        throw new ApiError('La storia richiede una sola foto.', 400);
      const { db, user } = nativeIdentity!;
      const asset = checked(
        await db.from('media_assets').select('path,mime')
          .eq('path', value.media_path).eq('owner_id', user.id).maybeSingle(),
      );
      if (!asset || !['image/jpeg', 'video/mp4'].includes(asset.mime))
        throw new ApiError('Scegli una foto JPEG o un video MP4 caricato dal tuo account.', 400);
      return json(await mutate({
        type: 'post', body: value.body, kind: 'story',
        media_path: value.media_path, alt: value.alt,
        content_warning: value.content_warning,
      }, false, nativeIdentity));
    }
    if (route === 'native/post') {
      const value = postInput.parse(await body(request, 192_000));
      if (value.kind !== 'post') throw new ApiError('Formato non disponibile.', 400);
      return json(await mutate({ ...value, type: 'post' }, false, nativeIdentity));
    }
    if (route === 'auth/recover') {
      const data = passwordResetRequest.parse(await body(request));
      await enforceAuthRate(data.email, 'recover');
      const db = await database();
      const started = Date.now();
      await db.auth.resetPasswordForEmail(data.email, {
        redirectTo: new URL('/auth/callback?next=/account/password', process.env.APP_ORIGIN!).href,
      });
      await new Promise((resolve) =>
        setTimeout(resolve, Math.max(0, 650 - (Date.now() - started))),
      );
      return json({ ok: true });
    }
    if (route === 'auth/password') {
      const data = passwordUpdate.parse(await body(request));
      const db = await database();
      const user = await db.auth.getUser();
      if (user.error || !user.data.user) throw new ApiError('Il link non è più valido.', 401);
      checked(await db.auth.updateUser({ password: data.password }));
      const closed = await db.auth.signOut({ scope: 'global' });
      if (closed.error)
        throw new ApiError(
          'Password cambiata. Non è stato possibile chiudere tutte le sessioni: contatta il gestore della beta.',
          503,
        );
      return json({ ok: true });
    }
    if (route === 'auth/mfa') {
      const value = mfaAction.parse(await body(request));
      const { db } = await activeAccount();
      if (value.action === 'enroll') {
        const factors = checked(await db.auth.mfa.listFactors());
        if (factors.totp.some((factor) => factor.status === 'verified'))
          throw new ApiError('La verifica in due passaggi è già attiva.', 409);
        for (const factor of factors.all.filter((item) => item.status === 'unverified'))
          checked(await db.auth.mfa.unenroll({ factorId: factor.id }));
        const enrolled = checked(
          await db.auth.mfa.enroll({ factorType: 'totp', friendlyName: 'SN Authenticator' }),
        );
        return json({
          factorId: enrolled.id,
          qrCode: enrolled.totp.qr_code,
          secret: enrolled.totp.secret,
        });
      }
      if (value.action === 'verify') {
        checked(
          await db.auth.mfa.challengeAndVerify({
            factorId: value.factorId,
            code: value.code,
          }),
        );
        return json(await mfaState());
      }
      const factors = checked(await db.auth.mfa.listFactors());
      const target = factors.all.find((factor) => factor.id === value.factorId);
      if (!target) throw new ApiError('Metodo di verifica non trovato.', 404);
      if (target.status === 'verified') {
        const assurance = checked(await db.auth.mfa.getAuthenticatorAssuranceLevel());
        if (assurance.currentLevel !== 'aal2')
          throw new ApiError('Verifica prima il codice dell’app authenticator.', 403);
      }
      checked(await db.auth.mfa.unenroll({ factorId: value.factorId }));
      return json(await mfaState());
    }
    if (route === 'auth/sessions') {
      const value = z
        .discriminatedUnion('action', [
          z.object({ action: z.literal('revoke'), sessionId: z.uuid() }),
          z.object({ action: z.literal('revoke-others') }),
        ])
        .parse(await body(request));
      const { db } = await identity();
      if (value.action === 'revoke')
        checked(await db.rpc('revoke_my_session', { target_id: value.sessionId }));
      else {
        const closed = await db.auth.signOut({ scope: 'others' });
        if (closed.error) throw new ApiError('Non è stato possibile chiudere le altre sessioni.');
      }
      return json(checked(await db.rpc('my_sessions')));
    }
    if (route === 'auth/login' || route === 'auth/signup') {
      const input = await body(request);
      const db = await database();
      if (route === 'auth/signup') {
        const data = signupCredentials.parse(input);
        await enforceAuthRate(data.email, 'signup');
        if (!process.env.PRIVACY_CONTACT_EMAIL)
          throw new ApiError('Le registrazioni della beta non sono ancora aperte.', 503);
        const admin = adminDatabase();
        const invite = await admin.rpc('signup_invite_status', {
          candidate_token: data.invite,
          candidate_email: data.email,
        });
        if (invite.error)
          throw new ApiError('Non è stato possibile verificare il codice invito. Riprova.', 503);
        if (invite.data === 'missing') throw new ApiError('Codice invito non riconosciuto.', 400);
        if (invite.data === 'used')
          throw new ApiError('Questo codice invito è già stato usato.', 409);
        if (invite.data === 'expired')
          throw new ApiError('Questo codice invito è scaduto. Chiedine uno nuovo.', 410);
        if (invite.data === 'email_mismatch')
          throw new ApiError('Il codice invito è stato creato per un altro indirizzo email.', 400);
        const usernameTaken = await admin
          .from('profiles')
          .select('id')
          .ilike('username', data.username)
          .limit(1);
        if (usernameTaken.error)
          throw new ApiError('Non è stato possibile verificare il nome utente. Riprova.', 503);
        if (usernameTaken.data.length)
          throw new ApiError('Questo nome utente è già in uso. Scegline un altro.', 409);
        const result = await db.auth.signUp({
          email: data.email,
          password: data.password,
          options: {
            emailRedirectTo: new URL('/auth/callback', process.env.APP_ORIGIN!).href,
            data: { username: data.username, invite_code: data.invite },
          },
        });
        if (result.error)
          throw new ApiError('Registrazione non riuscita. Verifica l’invito e i dati.', 400);
        if (result.data.user?.identities?.length === 0)
          throw new ApiError(
            'Questa email è già associata a un account. Accedi oppure usa “Password dimenticata?”.',
            409,
          );
        return json({ confirmationRequired: !result.data.session });
      }
      const data = loginCredentials.parse(input);
      await enforceAuthRate(data.email, 'login');
      const result = await signInWithPassword(db, data.email, data.password);
      if (result.mfaRequired) return json({ mfaRequired: true, factorId: result.factorId });
      return json({ ok: true });
    }
    if (route === 'auth/logout') {
      const db = await database();
      checked(await db.auth.signOut());
      return json({ ok: true });
    }
    if (route === 'chat/device') {
      const { db, user } = await identity();
      const value = publicDeviceInput.parse(await body(request));
      if (value.user_id !== user.id) throw new ApiError('Accesso negato.', 403);
      const existing = checked(await db.from('chat_devices').select('*').eq('id', value.id));
      if (existing.length) {
        if (
          JSON.stringify(existing[0].public_key) !== JSON.stringify(value.public_key) &&
          (existing[0].public_key.x !== value.public_key.x ||
            existing[0].public_key.y !== value.public_key.y)
        )
          throw new ApiError('La chiave del browser è cambiata.', 409);
      } else
        checked(
          await db.from('chat_devices').upsert(value, { onConflict: 'id', ignoreDuplicates: true }),
        );
      return json({ ok: true });
    }
    if (route === 'chat/delivered') {
      const { db } = await identity();
      const value = z
        .object({
          receipts: z
            .array(z.object({ id: userId, revision: z.number().int().nonnegative() }))
            .max(100),
        })
        .parse(await body(request));
      for (const r of value.receipts)
        checked(
          await db.rpc('acknowledge_chat_revision', {
            message_id: r.id,
            expected_revision: r.revision,
          }),
        );
      return json({ ok: true });
    }
    if (route === 'chat/groups') return json(await mutateChatGroup(await body(request)));
    if (route === 'chat/groups/message')
      return json(await sendChatGroupMessage(await body(request)));
    if (route === 'chat/groups/receipt')
      return json(await acknowledgeChatGroupMessage(await body(request)));
    if (route === 'action') {
      const action = await body(request);
      const actionType = z.object({ type: z.string() }).passthrough().parse(action).type;
      const compact =
        ['share', 'like', 'view-story'].includes(actionType) ||
        (['bookmark', 'read-notifications'].includes(actionType) &&
          request.nextUrl.searchParams.get('compact') === '1');
      return json(
        await (request.nextUrl.searchParams.get('home') === '1'
          ? mutate(action, !compact, undefined, true)
          : mutate(action, !compact)),
      );
    }
    if (route === 'account/delete') {
      const data = z
        .object({ password: z.string().min(1).max(128), confirmation: z.literal('ELIMINA') })
        .parse(await body(request));
      return json(await deleteAccount(data.password));
    }
    if (route === 'upload' || route === 'native/upload') {
      if (Number(request.headers.get('content-length')) > LIMITS.videoFile + 20000)
        throw new ApiError('Il file supera 20 MB.', 413);
      const { db, user } = nativeIdentity ?? (await identity());
      const contentType = request.headers.get('content-type');
      if (!contentType?.startsWith('multipart/form-data;'))
        throw new ApiError('Formato non valido.', 415);
      const payload = await readLimited(request, LIMITS.videoFile + 20000);
      const form = await new Response(payload as BodyInit, {
        headers: { 'Content-Type': contentType },
      }).formData();
      const file = form.get('file');
      if (
        !(file instanceof File) ||
        !(form.get('scope') === 'encrypted-chat'
          ? file.type === 'application/octet-stream'
          : form.get('scope') === 'chat'
            ? chatFileKind(file.type)
            : fileKind(file.type)) ||
        file.size > (file.type.startsWith('video/') ? LIMITS.videoFile : LIMITS.file) ||
        !file.size
      )
        throw new ApiError('Carica un’immagine entro 3 MiB o un video entro 20 MB.');
      const bytes = new Uint8Array(await file.arrayBuffer());
      const match =
        (form.get('scope') === 'encrypted-chat' && file.type === 'application/octet-stream') ||
        (file.type === 'image/jpeg'
          ? bytes[0] === 255 && bytes[1] === 216
          : file.type === 'image/png'
            ? bytes[0] === 137 && bytes[1] === 80
            : file.type === 'image/webp'
              ? new TextDecoder().decode(bytes.slice(8, 12)) === 'WEBP'
              : ['video/mp4', 'video/quicktime', 'audio/mp4'].includes(file.type)
                ? new TextDecoder().decode(bytes.slice(4, 8)) === 'ftyp'
                : file.type === 'audio/ogg'
                  ? new TextDecoder().decode(bytes.slice(0, 4)) === 'OggS'
                  : bytes[0] === 26 && bytes[1] === 69 && bytes[2] === 223 && bytes[3] === 163);
      if (!match) throw new ApiError('Il contenuto del file non corrisponde al formato.');
      const path = `${user.id}/${crypto.randomUUID()}`;
      checked(
        await db
          .from('media_assets')
          .insert({ path, owner_id: user.id, bytes: bytes.byteLength, mime: file.type }),
      );
      checked(
        // Only this measured, reserved body may reach privileged Storage insertion.
        await adminDatabase()
          .storage.from('media')
          .upload(path, bytes, { contentType: file.type, upsert: false, cacheControl: '0' }),
      );
      return json({ path, mime: file.type });
    }
    if (route === 'maintenance') {
      // Operational job is authenticated separately, with same-origin check plus a secret.
      const secret = process.env.CRON_SECRET;
      const supplied = Buffer.from(request.headers.get('authorization') ?? '');
      const expected = Buffer.from(`Bearer ${secret}`);
      if (
        !secret ||
        secret.length < 32 ||
        supplied.length !== expected.length ||
        !timingSafeEqual(supplied, expected)
      )
        throw new ApiError('Accesso negato.', 403);
      const admin = adminDatabase();
      checked(await admin.from('posts').delete().lt('expires_at', new Date().toISOString()));
      checked(await admin.from('messages').delete().lt('expires_at', new Date().toISOString()));
      const assets = checked(await admin.rpc('claim_media_cleanup')) as string[];
      let removed = 0;
      for (const path of assets) {
        checked(await admin.storage.from('media').remove([path]));
        checked(await admin.from('media_assets').delete().eq('path', path));
        removed++;
      }
      const pending = checked(await admin.rpc('pending_account_deletions')) as { id: string }[];
      for (const profile of pending) {
        const owned = checked(
          await admin.from('media_assets').select('path').eq('owner_id', profile.id),
        );
        for (let i = 0; i < owned.length; i += 100)
          checked(
            await admin.storage.from('media').remove(owned.slice(i, i + 100).map((a) => a.path)),
          );
        checked(await admin.auth.admin.deleteUser(profile.id));
      }
      const federation = await processFederationQueue();
      checked(await admin.rpc('refresh_product_metrics'));
      return json({ removed, federation });
    }
    return json({ error: 'Endpoint non trovato.' }, 404);
  } catch (error) {
    return errorResponse(error);
  }
}
