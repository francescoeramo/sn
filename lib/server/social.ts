import 'server-only';
import { z } from 'zod';
import {
  LIMITS,
  profileTextInput,
  moderateAccountInput,
  postInput,
  userId,
  encryptedMessageInput,
  noteInput,
  noteReviewInput,
  bookmarkInput,
  chatSettingsInput,
  receiptInput,
  editMessageInput,
  deleteMessageInput,
  circleInput,
  circleInviteInput,
  circleResponseInput,
  circleIdInput,
  circleMemberInput,
  circleRoleInput,
  circleUpdateInput,
  eventInput,
  eventDetailsInput,
  eventPhotoIdInput,
  eventPhotoInput,
  eventResponseInput,
  eventUpdateInput,
  digestPreferenceInput,
  digestSourceInput,
  postIdInput,
  collaboratorInput,
  collaborationResponseInput,
  collaboratorPermissionInput,
  albumItemInput,
  albumItemIdInput,
  reactionInput,
  commentInput,
  mentionPreferenceInput,
  shareInput,
  explorePreferenceInput,
  storyViewInput,
} from '@/lib/core/rules';
import { identity, checked, adminDatabase, ApiError } from './supabase';
import { enqueueFederatedActivity, ensureFederationActorKey, publicPostBy } from './federation';
import { activityPubPlainText, createDocument, deleteDocument } from '@/lib/core/federation';
import type {
  Bookmark,
  FederationBlock,
  ModerationAccount,
  Post,
  ProductMetric,
  RemotePost,
  RemoteReport,
  SavedCursor,
  SavedPage,
} from '@/lib/core/types';

type Database = Awaited<ReturnType<typeof identity>>['db'];
async function bookmarksFor(db: Database): Promise<Bookmark[]> {
  const rows: Bookmark[] = [];
  for (let offset = 0; ; offset += 1000) {
    const batch = checked(
      await db
        .from('bookmarks')
        .select('*')
        .order('post_id')
        .range(offset, offset + 999),
    ) as Bookmark[];
    rows.push(...batch);
    if (batch.length < 1000) return rows;
  }
}
async function savedPageFor(db: Database, before?: SavedCursor, native = false): Promise<SavedPage> {
  let query = db
    .from('bookmarks')
    .select(
      native
        ? 'created_at,post_id,post:posts!inner(*,media:post_media(*),poll:polls(*,options:poll_options(*)),collaboration:collaborative_posts(post_id))'
        : 'created_at,post_id,post:posts!inner(*,media:post_media(*),notes:community_notes(*),poll:polls(*,options:poll_options(*)))',
    )
    .order('created_at', { ascending: false })
    .order('post_id', { ascending: false })
    .limit(native ? 41 : 40);
  if (native) query = query.eq('post.kind', 'post');
  if (before)
    query = query.or(
      `created_at.lt.${before.created_at},and(created_at.eq.${before.created_at},post_id.lt.${before.post_id})`,
    );
  const rows = checked(await query) as unknown as {
    created_at: string;
    post_id: string;
    post: Post;
  }[];
  const posts = rows.slice(0, 40);
  const last = posts.at(-1);
  return {
    posts: posts.map((r) => r.post),
    nextCursor:
      rows.length >= (native ? 41 : 40) && last ? { created_at: last.created_at, post_id: last.post_id } : null,
  };
}
async function remotePostsFor(userId: string): Promise<RemotePost[]> {
  const db = adminDatabase();
  const [objectResult, hiddenResult] = await Promise.all([
    db
      .from('federation_remote_objects')
      .select('object_id,remote_actor,content,summary,published_at,received_at,updated_at')
      .eq('local_actor_id', userId)
      .is('deleted_at', null)
      .is('hidden_at', null)
      .order('received_at', { ascending: false })
      .limit(40),
    db.from('federation_remote_reports').select('object_id').eq('status', 'hidden'),
  ]);
  const hidden = new Set(
    (checked(hiddenResult) as { object_id: string }[]).map((item) => item.object_id),
  );
  const objects = (
    checked(objectResult) as {
      object_id: string;
      remote_actor: string;
      content: string;
      summary: string | null;
      published_at: string | null;
      received_at: string;
      updated_at: string | null;
    }[]
  ).filter((item) => !hidden.has(item.object_id));
  const actors = [...new Set(objects.map((item) => item.remote_actor))];
  const keys = actors.length
    ? (checked(
        await db
          .from('federation_remote_actor_keys')
          .select('remote_actor,username,display_name,fetched_at')
          .in('remote_actor', actors)
          .order('fetched_at', { ascending: false }),
      ) as {
        remote_actor: string;
        username: string | null;
        display_name: string | null;
        fetched_at: string;
      }[])
    : [];
  const identities = new Map(keys.map((key) => [key.remote_actor, key]));
  return objects.map((item) => {
    const identity = identities.get(item.remote_actor);
    const actor = new URL(item.remote_actor);
    const fallback = actor.pathname.split('/').filter(Boolean).at(-1) ?? actor.hostname;
    return {
      id: item.object_id,
      actor: item.remote_actor,
      username: identity?.username ?? fallback,
      display_name: identity?.display_name ?? identity?.username ?? fallback,
      host: actor.host,
      body: activityPubPlainText(item.content),
      content_warning: activityPubPlainText(item.summary ?? ''),
      created_at: item.published_at ?? item.received_at,
      updated_at: item.updated_at,
    };
  });
}
export async function setBookmark(
  { db, user }: Pick<Identity, 'db' | 'user'>,
  value: { post_id: string; saved: boolean },
) {
  checked(
    value.saved
      ? await db
          .from('bookmarks')
          .upsert(
            { user_id: user.id, post_id: value.post_id },
            { onConflict: 'user_id,post_id', ignoreDuplicates: true },
          )
      : await db.from('bookmarks').delete().eq('user_id', user.id).eq('post_id', value.post_id),
  );
}
export async function savedPage(before?: SavedCursor, subject?: Identity) {
  const { db } = subject ?? (await identity());
  return savedPageFor(db, before, subject !== undefined);
}

type Identity = Awaited<ReturnType<typeof identity>>;

export async function snapshot(existingIdentity?: Identity, homeOnly = false) {
  const { db, user, profile } = existingIdentity ?? (await identity());
  const later = <T>(query: PromiseLike<T>) =>
    homeOnly ? Promise.resolve({ data: [], error: null }) : query;
  const results = await Promise.all([
    db
      .from('profiles')
      .select(
        'id,username,display_name,bio,is_private,connections_visibility,federation_enabled,color,created_at',
      )
      .order('created_at')
      .limit(20),
    db
      .from('posts')
      .select(
        '*, media:post_media(*), notes:community_notes(*), poll:polls(*,options:poll_options(*))',
      )
      .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`)
      .order('created_at', { ascending: false })
      .order('id', { ascending: false })
      .limit(40),
    db.from('comments').select('*').order('created_at', { ascending: false }).limit(300),
    db.from('likes').select('*').limit(1000),
    db.from('follows').select('*'),
    later(
      db
        .from('messages')
        .select('*')
        .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`)
        .order('created_at', { ascending: false })
        .limit(100),
    ),
    db.from('notifications').select('*').order('created_at', { ascending: false }).limit(50),
    later(db.from('reports').select('*').order('created_at', { ascending: false }).limit(50)),
    later(
      db.from('moderation_audit').select('*').order('created_at', { ascending: false }).limit(100),
    ),
    db.from('blocks').select('*'),
    db.rpc('my_usage'),
    later(
      db
        .from('community_notes')
        .select('*, post:posts(body)')
        .order('created_at', { ascending: false })
        .limit(500),
    ),
    db.from('circles').select('*').order('updated_at', { ascending: false }),
    db.from('circle_members').select('*').order('created_at'),
    db.from('circle_posts').select('*').order('created_at', { ascending: false }).limit(500),
    later(db.from('events').select('*').order('starts_at', { ascending: true }).limit(200)),
    later(
      db.from('event_responses').select('*').order('updated_at', { ascending: false }).limit(2000),
    ),
    later(
      db.from('event_updates').select('*').order('created_at', { ascending: true }).limit(1000),
    ),
    later(db.from('event_photos').select('*').order('created_at', { ascending: true }).limit(1000)),
    later(db.from('digest_preferences').select('*').limit(1)),
    later(
      db.from('digest_sources').select('*').order('created_at', { ascending: true }).limit(200),
    ),
    later(
      db
        .from('digest_deliveries')
        .select('*')
        .order('generated_at', { ascending: false })
        .limit(10),
    ),
    later(
      db
        .from('collaborative_posts')
        .select('*')
        .order('created_at', { ascending: false })
        .limit(200),
    ),
    later(
      db.from('collaborators').select('*').order('created_at', { ascending: true }).limit(1000),
    ),
    later(db.from('album_items').select('*').order('created_at', { ascending: true }).limit(1000)),
    db.from('reactions').select('*').eq('user_id', user.id).limit(3000),
    later(db.from('mention_preferences').select('*').eq('user_id', user.id).limit(1)),
    later(db.from('mentions').select('*').limit(500)),
    db.from('shares').select('*').order('created_at', { ascending: false }).limit(500),
    db.from('explore_preferences').select('*').eq('user_id', user.id).limit(10),
    db.from('story_views').select('*').order('viewed_at', { ascending: true }).limit(2000),
  ]);
  const [
    profiles,
    posts,
    comments,
    likes,
    follows,
    messages,
    notifications,
    reports,
    moderationAudit,
    blocks,
    usage,
    notes,
    circles,
    circleMembers,
    circlePosts,
    events,
    eventResponses,
    eventUpdates,
    eventPhotos,
    digestPreferences,
    digestSources,
    digestDeliveries,
    collaborativePosts,
    collaborators,
    albumItems,
    reactions,
    mentionPreferences,
    mentions,
    shares,
    explorePreferences,
    storyViews,
  ] = results.map((r) => checked(r));
  const [bookmarks, saved, pollResults, remotePosts] = await Promise.all([
    bookmarksFor(db),
    homeOnly ? Promise.resolve({ posts: [], nextCursor: null }) : savedPageFor(db),
    db.rpc('poll_results', { target_polls: posts.map((post: Post) => post.id) }).then(checked),
    remotePostsFor(user.id),
  ]);
  const [moderationAccounts, remoteReports, federationBlocks, productMetrics] =
    usage.isAdmin && !homeOnly
      ? await Promise.all([
          db.rpc('moderation_accounts').then((result) => checked(result) as ModerationAccount[]),
          db
            .from('federation_remote_reports')
            .select('*')
            .eq('status', 'open')
            .order('created_at', { ascending: false })
            .limit(50)
            .then((result) => checked(result) as RemoteReport[]),
          db
            .rpc('federation_blocked_instances')
            .then((result) => checked(result) as FederationBlock[]),
          db
            .from('product_metrics_daily')
            .select('*')
            .order('day', { ascending: false })
            .limit(300)
            .then((result) => checked(result) as ProductMetric[]),
        ])
      : [[], [], [], []];
  return {
    bookmarks,
    saved,
    circles,
    circleMembers,
    circlePosts,
    events,
    eventResponses,
    eventUpdates,
    eventPhotos,
    digestPreferences,
    digestSources,
    digestDeliveries,
    collaborativePosts,
    collaborators,
    albumItems,
    reactions,
    mentionPreferences,
    mentions,
    shares,
    explorePreferences,
    storyViews,
    productMetrics,
    notes,
    pollResults,
    me: profile,
    profiles,
    posts,
    remotePosts,
    comments,
    likes,
    follows,
    messages,
    notifications,
    reports,
    moderationAudit,
    moderationAccounts,
    remoteReports,
    federationBlocks,
    blocks,
    usage: {
      bytes: usage.bytes,
      total_bytes: usage.total_bytes,
      members: usage.members,
      max_members: LIMITS.members,
      uploads_enabled: usage.uploads_enabled,
    },
    isAdmin: usage.isAdmin,
    user_id: user.id,
    nextCursor: posts.length === 40 ? posts.at(-1).created_at : null,
    nextPostId: posts.length === 40 ? posts.at(-1).id : null,
  };
}

export async function mutate(
  input: unknown,
  includeSnapshot = true,
  existingIdentity?: Identity,
  homeOnly = false,
) {
  const { db, user, profile } = existingIdentity ?? (await identity());
  const obj = z.object({ type: z.string() }).passthrough().parse(input);
  switch (obj.type) {
    case 'complete-onboarding':
      checked(
        await db
          .from('profiles')
          .update({ onboarded_at: new Date().toISOString() })
          .eq('id', user.id),
      );
      break;
    case 'create-circle': {
      const value = circleInput.parse(obj);
      checked(
        await db.rpc('create_circle', {
          circle_name: value.name,
          circle_description: value.description,
          circle_image: value.image_path,
        }),
      );
      break;
    }
    case 'invite-circle': {
      const value = circleInviteInput.parse(obj);
      checked(
        await db.rpc('invite_circle_member', {
          target_circle: value.circle_id,
          other: value.user_id,
        }),
      );
      break;
    }
    case 'respond-circle': {
      const value = circleResponseInput.parse(obj);
      checked(
        await db.rpc('respond_circle_invite', {
          target_circle: value.circle_id,
          accept_invite: value.accept,
        }),
      );
      break;
    }
    case 'update-circle': {
      const value = circleUpdateInput.parse(obj);
      checked(
        await db.rpc('update_circle', {
          target_circle: value.circle_id,
          circle_name: value.name,
          circle_description: value.description,
          circle_image: value.image_path,
        }),
      );
      break;
    }
    case 'set-circle-role': {
      const value = circleRoleInput.parse(obj);
      checked(
        await db.rpc('set_circle_member_role', {
          target_circle: value.circle_id,
          other: value.user_id,
          new_role: value.role,
        }),
      );
      break;
    }
    case 'remove-circle-member': {
      const value = circleMemberInput.parse(obj);
      checked(
        await db.rpc('remove_circle_member', {
          target_circle: value.circle_id,
          other: value.user_id,
        }),
      );
      break;
    }
    case 'create-event': {
      const value = eventInput.parse(obj);
      checked(
        await db.rpc('create_event', {
          event_title: value.title,
          event_description: value.description,
          event_location: value.location,
          event_starts_at: value.starts_at,
          event_ends_at: value.ends_at,
          event_circle: value.circle_id,
          event_capacity: value.capacity,
        }),
      );
      break;
    }
    case 'respond-event': {
      const value = eventResponseInput.parse(obj);
      checked(
        await db.rpc('respond_event', {
          target_event: value.event_id,
          next_response: value.response,
        }),
      );
      break;
    }
    case 'cancel-event': {
      const eventId = userId.parse(obj.event_id);
      checked(await db.rpc('cancel_event', { target_event: eventId }));
      break;
    }
    case 'event-update': {
      const value = eventUpdateInput.parse(obj);
      checked(
        await db.rpc('create_event_update', {
          target_event: value.event_id,
          update_kind: value.kind,
          update_body: value.body,
        }),
      );
      break;
    }
    case 'update-event': {
      const value = eventDetailsInput.parse(obj);
      checked(
        await db.rpc('update_event', {
          target_event: value.event_id,
          event_title: value.title,
          event_description: value.description,
          event_location: value.location,
          event_starts_at: value.starts_at,
          event_ends_at: value.ends_at,
          event_circle: value.circle_id,
          event_capacity: value.capacity,
        }),
      );
      break;
    }
    case 'add-event-photo': {
      const value = eventPhotoInput.parse(obj);
      checked(
        await db.rpc('add_event_photo', {
          target_event: value.event_id,
          photo_path: value.media_path,
          photo_caption: value.caption,
        }),
      );
      break;
    }
    case 'remove-event-photo': {
      const value = eventPhotoIdInput.parse(obj);
      checked(await db.rpc('remove_event_photo', { target_photo: value.photo_id }));
      break;
    }
    case 'digest-preferences': {
      const value = digestPreferenceInput.parse(obj);
      checked(
        await db.from('digest_preferences').upsert(
          {
            user_id: user.id,
            enabled: value.enabled,
            frequency: value.frequency,
            time_slot: value.time_slot,
            timezone: value.timezone,
            channel: value.channel,
            email_consent: value.email_consent,
            email_consent_at: value.email_consent ? new Date().toISOString() : null,
            updated_at: new Date().toISOString(),
          },
          { onConflict: 'user_id' },
        ),
      );
      break;
    }
    case 'digest-source': {
      const value = digestSourceInput.parse(obj);
      if (value.source_type === 'person' || value.source_type === 'circle')
        userId.parse(value.source_id);
      checked(
        await db.from('digest_sources').upsert(
          {
            user_id: user.id,
            source_type: value.source_type,
            source_id: value.source_id,
            enabled: value.enabled,
          },
          { onConflict: 'user_id,source_type,source_id' },
        ),
      );
      break;
    }
    case 'digest-refresh': {
      checked(await db.rpc('digest_refresh'));
      break;
    }
    case 'open-collaboration': {
      const value = postIdInput.parse(obj);
      checked(await db.rpc('open_collaboration', { target_post: value.post_id }));
      break;
    }
    case 'invite-collaborator': {
      const value = collaboratorInput.parse(obj);
      checked(
        await db.rpc('invite_collaborator', {
          target_post: value.post_id,
          other: value.user_id,
        }),
      );
      break;
    }
    case 'respond-collaboration': {
      const value = collaborationResponseInput.parse(obj);
      checked(
        await db.rpc('respond_collaboration', {
          target_post: value.post_id,
          accept_invite: value.accept,
        }),
      );
      break;
    }
    case 'remove-collaborator': {
      const value = collaboratorInput.parse(obj);
      checked(
        await db.rpc('remove_collaborator', {
          target_post: value.post_id,
          other: value.user_id,
        }),
      );
      break;
    }
    case 'set-collaborator-permission': {
      const value = collaboratorPermissionInput.parse(obj);
      checked(
        await db.rpc('set_collaborator_permission', {
          target_post: value.post_id,
          other: value.user_id,
          allow_media: value.can_media,
          allow_caption: value.can_caption,
          allow_update: value.can_update,
        }),
      );
      break;
    }
    case 'close-album': {
      const value = postIdInput.parse(obj);
      checked(await db.rpc('close_album', { target_post: value.post_id }));
      break;
    }
    case 'add-album-item': {
      const value = albumItemInput.parse(obj);
      checked(
        await db.rpc('add_album_item', {
          target_post: value.post_id,
          item_path: value.media_path,
          item_caption: value.caption,
        }),
      );
      break;
    }
    case 'remove-album-item': {
      const value = albumItemIdInput.parse(obj);
      checked(await db.rpc('remove_album_item', { target_item: value.item_id }));
      break;
    }
    case 'leave-circle': {
      const value = circleIdInput.parse(obj);
      checked(await db.rpc('leave_circle', { target_circle: value.circle_id }));
      break;
    }
    case 'archive-circle': {
      const value = circleIdInput.parse(obj);
      checked(await db.rpc('archive_circle', { target_circle: value.circle_id }));
      break;
    }
    case 'delete-circle': {
      const value = circleIdInput.parse(obj);
      checked(await db.rpc('delete_circle', { target_circle: value.circle_id }));
      break;
    }
    case 'chat-settings': {
      const v = chatSettingsInput.parse(obj);
      checked(
        await db.rpc('set_chat_settings', {
          other: v.user_id,
          temporary: v.temporary,
          duration: v.duration,
        }),
      );
      break;
    }
    case 'chat-receipt': {
      const v = receiptInput.parse(obj);
      checked(
        await db.rpc('chat_receipt', {
          message_id: v.message_id,
          expected_revision: v.revision,
          was_read: v.read,
        }),
      );
      break;
    }
    case 'edit-message': {
      const v = editMessageInput.parse(obj);
      checked(
        await db.rpc('edit_chat_message', {
          message_id: v.message_id,
          packet: v.encrypted,
          media: v.media_path,
        }),
      );
      break;
    }
    case 'delete-message': {
      const v = deleteMessageInput.parse(obj);
      checked(
        await db.rpc('delete_chat_message', { message_id: v.message_id, for_everyone: v.everyone }),
      );
      break;
    }
    case 'propose-note': {
      const value = noteInput.parse(obj);
      checked(await db.from('community_notes').insert({ ...value, author_id: user.id }));
      break;
    }
    case 'review-note': {
      const value = noteReviewInput.parse(obj);
      checked(
        await db.rpc('review_community_note', {
          note_id: value.note_id,
          approve: value.approve,
          reason: value.reason,
        }),
      );
      break;
    }
    case 'post': {
      const v = postInput.parse(obj);
      if (v.circle_ids?.length && v.poll)
        checked(
          await db.rpc('create_circle_poll', {
            target_circles: v.circle_ids,
            question: v.body,
            warning: v.content_warning,
            options: v.poll.options,
            duration_seconds: v.poll.duration,
          }),
        );
      else if (v.circle_ids?.length && v.media?.length)
        checked(
          await db.rpc('create_circle_post_with_media', {
            target_circles: v.circle_ids,
            post_body: v.body,
            warning: v.content_warning,
            media_items: v.media,
          }),
        );
      else if (v.circle_ids?.length)
        checked(
          await db.rpc('create_circle_post', {
            target_circles: v.circle_ids,
            post_body: v.body,
            warning: v.content_warning,
            media: v.media_path,
            alternative: v.alt,
          }),
        );
      else if (v.poll)
        checked(
          await db.rpc('create_poll', {
            question: v.body,
            warning: v.content_warning,
            options: v.poll.options,
            duration_seconds: v.poll.duration,
          }),
        );
      else {
        const post = checked(
          await db
            .from('posts')
            .insert({
              author_id: user.id,
              body: v.body,
              content_warning: v.content_warning,
              kind: v.kind,
              media_path: v.media_path,
              alt: v.alt,
            })
            .select('id,activity_key')
            .single(),
        );
        try {
          if (v.media?.length)
            checked(
              await db.from('post_media').insert(
                v.media.map((item, position) => ({
                  post_id: post.id,
                  owner_id: user.id,
                  media_path: item.media_path,
                  media_type: item.media_type ?? null,
                  alt: item.alt,
                  caption: item.caption,
                  position,
                })),
              ),
            );
          if (v.collaborators) {
            checked(await db.rpc('open_collaboration', { target_post: post.id }));
            for (const other of v.collaborators)
              checked(await db.rpc('invite_collaborator', { target_post: post.id, other }));
          }
          const federated = await publicPostBy(post.activity_key);
          if (federated && process.env.APP_ORIGIN)
            await enqueueFederatedActivity(
              user.id,
              createDocument(process.env.APP_ORIGIN, federated),
            );
        } catch {
          // The post exists: callers must reconcile instead of repeating the write.
          throw new ApiError(
            v.collaborators
              ? 'Il post è stato creato; foto o inviti non confermati. Controlla la collaborazione dalla versione web prima di riprovare.'
              : 'Il post è stato creato; allegati o pubblicazione non confermati completamente. Controlla il post prima di riprovare.',
            500,
          );
        }
      }
      break;
    }
    case 'vote-poll': {
      checked(
        await db.rpc('vote_poll', {
          target_poll: userId.parse(obj.poll_id),
          target_option: userId.parse(obj.option_id),
        }),
      );
      break;
    }
    case 'bookmark': {
      const value = bookmarkInput.parse(obj);
      await setBookmark({ db, user }, value);
      break;
    }
    case 'like': {
      const id = userId.parse(obj.post_id);
      const existing = checked(
        await db.from('likes').select('*').eq('post_id', id).eq('user_id', user.id),
      );
      checked(
        existing.length
          ? await db.from('likes').delete().eq('post_id', id).eq('user_id', user.id)
          : await db.from('likes').insert({ post_id: id, user_id: user.id }),
      );
      break;
    }
    case 'view-story': {
      const value = storyViewInput.parse(obj);
      checked(
        await db
          .from('story_views')
          .upsert(
            { story_id: value.story_id, viewer_id: user.id },
            { onConflict: 'story_id,viewer_id', ignoreDuplicates: true },
          ),
      );
      break;
    }
    case 'comment': {
      const v = commentInput.parse(obj);
      checked(
        await db.from('comments').insert({
          post_id: v.post_id,
          body: v.body,
          parent_id: v.parent_id ?? null,
          quote: v.quote ?? '',
          author_id: user.id,
        }),
      );
      break;
    }
    case 'react': {
      const v = reactionInput.parse(obj);
      if (v.emoji === null) {
        checked(
          await db
            .from('reactions')
            .delete()
            .eq('user_id', user.id)
            .eq('target_type', v.target_type)
            .eq('target_id', v.target_id),
        );
      } else {
        checked(
          await db.from('reactions').upsert(
            {
              user_id: user.id,
              target_type: v.target_type,
              target_id: v.target_id,
              emoji: v.emoji,
            },
            { onConflict: 'user_id,target_type,target_id' },
          ),
        );
      }
      break;
    }
    case 'mention-preference': {
      const v = mentionPreferenceInput.parse(obj);
      checked(
        await db.from('mention_preferences').upsert(
          {
            user_id: user.id,
            mentions_enabled: v.enabled,
            updated_at: new Date().toISOString(),
          },
          { onConflict: 'user_id' },
        ),
      );
      break;
    }
    case 'explore-preference': {
      const v = explorePreferenceInput.parse(obj);
      checked(
        await db.from('explore_preferences').upsert(
          {
            user_id: user.id,
            section: v.section,
            hidden: v.hidden,
            updated_at: new Date().toISOString(),
          },
          { onConflict: 'user_id,section' },
        ),
      );
      break;
    }
    case 'share': {
      const v = shareInput.parse(obj);
      checked(
        await db.from('shares').insert({
          user_id: user.id,
          target_type: v.target_type,
          target_id: v.target_id,
          destination_type: v.destination_type,
          destination_id: v.destination_id,
          note: v.note,
        }),
      );
      break;
    }
    case 'follow': {
      const id = userId.parse(obj.user_id);
      const existing = checked(
        await db.from('follows').select('*').eq('follower_id', user.id).eq('following_id', id),
      );
      checked(
        existing.length
          ? await db.from('follows').delete().eq('follower_id', user.id).eq('following_id', id)
          : await db.from('follows').insert({ follower_id: user.id, following_id: id }),
      );
      break;
    }
    case 'accept': {
      const id = userId.parse(obj.user_id);
      checked(
        z.boolean().parse(obj.accept)
          ? await db
              .from('follows')
              .update({ accepted: true })
              .eq('follower_id', id)
              .eq('following_id', user.id)
          : await db.from('follows').delete().eq('follower_id', id).eq('following_id', user.id),
      );
      break;
    }
    case 'message': {
      const v = encryptedMessageInput.parse(obj);
      checked(
        await db.from('messages').upsert(
          {
            sender_id: user.id,
            recipient_id: v.user_id,
            id: v.id,
            body: '',
            encrypted: v.encrypted,
            media_path: v.media_path ?? null,
            ttl_seconds: v.ttl,
          },
          { onConflict: 'id', ignoreDuplicates: true },
        ),
      );
      break;
    }
    case 'profile': {
      const v = profileTextInput
        .extend({
          is_private: z.boolean(),
          connections_visibility: z.enum(['everyone', 'nobody', 'preview']).default('everyone'),
        })
        .parse(obj);
      checked(
        await db
          .from('profiles')
          .update(v.is_private ? { ...v, federation_enabled: false } : v)
          .eq('id', user.id),
      );
      break;
    }
    case 'federation': {
      const { enabled } = z.object({ enabled: z.boolean() }).parse(obj);
      if (enabled && profile.is_private)
        throw new ApiError('Rendi pubblico il profilo prima di attivare la federazione.');
      if (enabled && !(await ensureFederationActorKey(user.id)))
        throw new ApiError('Non è stato possibile preparare la chiave della federazione.', 503);
      checked(await db.from('profiles').update({ federation_enabled: enabled }).eq('id', user.id));
      break;
    }
    case 'read-notifications':
      checked(await db.from('notifications').update({ read: true }).eq('user_id', user.id));
      break;
    case 'delete-post': {
      const id = userId.parse(obj.post_id);
      const post = checked(
        await db
          .from('posts')
          .select('id,activity_key')
          .eq('id', id)
          .eq('author_id', user.id)
          .single(),
      );
      if (!post) throw new ApiError('Post non disponibile.', 404);
      const federated = await publicPostBy(post.activity_key);
      // Delete row first to revoke visibility immediately; maintenance removes the orphaned blob.
      checked(await db.from('posts').delete().eq('id', id).eq('author_id', user.id));
      if (federated && process.env.APP_ORIGIN)
        await enqueueFederatedActivity(
          user.id,
          deleteDocument(process.env.APP_ORIGIN, federated, crypto.randomUUID()),
        );
      break;
    }
    case 'report': {
      const v = z
        .object({ post_id: userId, reason: z.string().trim().min(5).max(1000) })
        .parse(obj);
      checked(await db.from('reports').insert({ ...v, reporter_id: user.id }));
      break;
    }
    case 'report-remote': {
      const v = z
        .object({
          object_id: z.string().url().max(2000),
          reason: z.string().trim().min(5).max(1000),
        })
        .parse(obj);
      checked(
        await db.rpc('report_federated_object', {
          target_object: v.object_id,
          report_reason: v.reason,
        }),
      );
      break;
    }
    case 'moderate': {
      const v = z.object({ report_id: userId, remove: z.boolean() }).parse(obj);
      checked(await db.rpc('moderate_report', { report_id: v.report_id, remove_post: v.remove }));
      break;
    }
    case 'moderate-remote': {
      const v = z.object({ report_id: userId, hide: z.boolean() }).parse(obj);
      checked(
        await db.rpc('moderate_federated_report', {
          target_report: v.report_id,
          hide_object: v.hide,
        }),
      );
      break;
    }
    case 'moderate-instance': {
      const v = z
        .object({
          hostname: z.string().trim().min(1).max(253),
          blocked: z.boolean(),
          reason: z.string().trim().min(10).max(500),
        })
        .parse(obj);
      checked(
        await db.rpc('set_federation_instance_blocked', {
          candidate: v.hostname,
          next_blocked: v.blocked,
          decision_reason: v.reason,
        }),
      );
      break;
    }
    case 'moderate-account': {
      const v = moderateAccountInput.parse(obj);
      checked(
        await db.rpc('set_account_ban', {
          target: v.user_id,
          next_disabled: v.disabled,
          duration: v.duration,
          decision_reason: v.reason,
        }),
      );
      break;
    }
    case 'block': {
      const id = userId.parse(obj.user_id);
      const existing = checked(
        await db.from('blocks').select('*').eq('blocker_id', user.id).eq('blocked_id', id),
      );
      checked(
        existing.length
          ? await db.from('blocks').delete().eq('blocker_id', user.id).eq('blocked_id', id)
          : await db.from('blocks').insert({ blocker_id: user.id, blocked_id: id }),
      );
      break;
    }
    default:
      throw new ApiError('Operazione non riconosciuta.');
  }
  if (includeSnapshot) return snapshot({ db, user, profile }, homeOnly);
  if (obj.type === 'bookmark') {
    const [bookmarks, saved] = await Promise.all([bookmarksFor(db), savedPageFor(db)]);
    return { bookmarks, saved };
  }
  return { ok: true };
}

export async function exportData() {
  const { db, user, profile } = await identity();
  const all: Record<string, unknown> = {
    exported_at: new Date().toISOString(),
    profile,
    email: user.email,
  };
  const avatar = await db.from('profile_avatars').select('jpeg').eq('profile_id', user.id).maybeSingle();
  // Older database deployments omit this optional feature.
  if (!['42P01', 'PGRST205'].includes(avatar.error?.code ?? '')) {
    all.profile_avatar = checked(avatar);
  }
  for (const [table, column] of [
    ['posts', 'author_id'],
    ['comments', 'author_id'],
    ['likes', 'user_id'],
    ['bookmarks', 'user_id'],
    ['media_assets', 'owner_id'],
    ['notifications', 'user_id'],
    ['reports', 'reporter_id'],
    ['blocks', 'blocker_id'],
    ['follows', ''],
    ['messages', ''],
    ['chat_devices', 'user_id'],
    ['community_notes', 'author_id'],
    ['circles', ''],
    ['circle_members', ''],
    ['circle_posts', ''],
    ['events', ''],
    ['event_responses', ''],
    ['event_updates', ''],
    ['event_photos', ''],
    ['digest_preferences', 'user_id'],
    ['digest_sources', 'user_id'],
    ['digest_deliveries', 'user_id'],
    ['collaborative_posts', ''],
    ['collaborators', ''],
    ['album_items', ''],
    ['post_media', 'owner_id'],
    ['reactions', 'user_id'],
    ['mention_preferences', 'user_id'],
    ['mentions', ''],
    ['shares', 'user_id'],
    ['explore_preferences', 'user_id'],
    ['story_views', 'viewer_id'],
  ]) {
    const rows: unknown[] = [];
    for (let offset = 0; ; offset += 500) {
      let query = db.from(table).select('*');
      if (column) query = query.eq(column, user.id);
      const batch = checked(
        await query
          .order(
            table === 'follows'
              ? 'follower_id'
              : table === 'likes'
                ? 'post_id'
                : table === 'media_assets'
                  ? 'path'
                  : table === 'blocks'
                    ? 'blocked_id'
                    : table === 'circle_members' || table === 'circle_posts'
                      ? 'circle_id'
                      : table === 'digest_preferences' || table === 'digest_sources'
                        ? 'user_id'
                        : table === 'collaborative_posts' || table === 'collaborators'
                          ? 'post_id'
                          : table === 'mention_preferences'
                            ? 'user_id'
                            : table === 'explore_preferences'
                              ? 'user_id'
                              : table === 'story_views'
                                ? 'story_id'
                                : 'id',
          )
          .range(offset, offset + 499),
      );
      rows.push(...batch);
      if (batch.length < 500) break;
    }
    all[table] = rows;
  }
  return all;
}

export async function deleteAccount(password: string) {
  const { db, user } = await identity();
  if (!user.email) throw new ApiError('Email non disponibile.');
  const reauth = await db.auth.signInWithPassword({ email: user.email, password });
  if (reauth.error) throw new ApiError('Password non corretta.', 403);
  const admin = adminDatabase();
  const token = reauth.data.session.access_token;
  checked(await admin.auth.admin.signOut(token, 'global'));
  // Record owner intent and disable access atomically. A moderation ban is not deletion consent.
  checked(await admin.rpc('begin_account_deletion', { target: user.id }));
  const assets = checked(await admin.from('media_assets').select('path').eq('owner_id', user.id));
  for (let i = 0; i < assets.length; i += 100)
    checked(await admin.storage.from('media').remove(assets.slice(i, i + 100).map((a) => a.path)));
  checked(await admin.auth.admin.deleteUser(user.id));
  await db.auth.signOut({ scope: 'local' });
  return { ok: true };
}
