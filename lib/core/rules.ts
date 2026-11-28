import { z } from 'zod';

// Browser validation runs under a CSP without unsafe-eval. Skip Zod's JIT
// capability probe; the server keeps its normal validation configuration.
if (typeof window !== 'undefined') z.config({ jitless: true });

export const LIMITS = {
  file: 3 * 1024 * 1024,
  videoFile: 20_000_000,
  user: 40 * 1024 * 1024,
  total: 800 * 1024 * 1024,
  members: 20,
  videoSeconds: 20,
};
export const profileTextInput = z.object({
  display_name: z.string().trim().min(1).max(60),
  bio: z.string().trim().max(300),
});
export const userId = z.string().uuid();
export const banDuration = z.enum(['3_days', '1_month', '6_months', '1_year', 'permanent']);
export const moderateAccountInput = z.object({
  user_id: userId,
  disabled: z.boolean(),
  reason: z.string().trim().min(10).max(500),
  duration: banDuration.default('permanent'),
});
// UTC calendar months, clamped to the final day like Postgres interval arithmetic.
export function banExpiry(duration: z.infer<typeof banDuration>, at: Date): string | null {
  if (duration === 'permanent') return null;
  if (duration === '3_days') return new Date(at.getTime() + 72 * 3600000).toISOString();
  const date = new Date(at);
  const day = date.getUTCDate();
  const months = duration === '1_month' ? 1 : duration === '6_months' ? 6 : 12;
  date.setUTCDate(1);
  date.setUTCMonth(date.getUTCMonth() + months);
  const last = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth() + 1, 0)).getUTCDate();
  date.setUTCDate(Math.min(day, last));
  return date.toISOString();
}
export const postInput = z
  .object({
    body: z.string().trim().max(2200),
    content_warning: z.string().trim().max(160).default(''),
    kind: z.enum(['post', 'story', 'reel']),
    media_path: z.string().max(200).nullable(),
    media: z
      .array(
        z.object({
          media_path: z.string().max(200),
          media_type: z.string().max(80).nullable().optional(),
          alt: z.string().trim().max(300),
          caption: z.string().trim().max(2200),
        }),
      )
      .max(10)
      .optional(),
    alt: z.string().trim().max(300),
    circle_ids: z.array(userId).max(5).optional(),
    collaborators: z.array(userId).max(10).optional(),
    poll: z
      .object({
        options: z.array(z.string().trim().min(1).max(100)).min(2).max(4),
        duration: z
          .union([z.literal(3600), z.literal(86400), z.literal(259200), z.literal(604800)])
          .nullable(),
      })
      .optional(),
  })
  .refine(
    (v) => v.body.length > 0 || v.media_path || v.media?.length,
    'Scrivi qualcosa o allega un file.',
  )
  .refine(
    (v) => v.kind === 'post' || v.media_path || v.media?.length,
    'Storie e reel richiedono un file.',
  )
  .refine(
    (v) => v.kind !== 'story' || v.body.length <= 128,
    'La descrizione della storia può contenere al massimo 128 caratteri.',
  )
  .refine(
    (v) => !v.poll || (v.kind === 'post' && !v.media_path && !v.media?.length && v.body.length > 0),
    'Il sondaggio richiede una domanda senza allegati.',
  )
  .refine(
    (v) => !v.circle_ids?.length || v.kind === 'post',
    'Nei canali puoi condividere post e sondaggi.',
  )
  .refine(
    (v) => !v.circle_ids || new Set(v.circle_ids).size === v.circle_ids.length,
    'Scegli ogni canale una sola volta.',
  )
  .refine(
    (v) =>
      !v.poll ||
      new Set(v.poll.options.map((option) => option.toLocaleLowerCase('it'))).size ===
        v.poll.options.length,
    'Le opzioni del sondaggio devono essere diverse.',
  )
  .refine(
    (v) =>
      !v.collaborators ||
      (v.kind === 'post' &&
        !v.poll &&
        !v.circle_ids?.length &&
        new Set(v.collaborators).size === v.collaborators.length),
    'La collaborazione richiede un post senza sondaggio o canali e inviti distinti.',
  );
export const bookmarkInput = z.object({ post_id: userId, saved: z.boolean() });
export const storyViewInput = z.object({ story_id: userId });
export const postCursorInput = z.object({
  created_at: z.iso.datetime({ offset: true }),
  post_id: userId,
});
export const savedCursorInput = postCursorInput;
export const EPHEMERAL_OPTIONS = [
  { label: '1 ora', seconds: 3600 },
  { label: '3 ore', seconds: 10800 },
  { label: '24 ore', seconds: 86400 },
  { label: '48 ore', seconds: 172800 },
  { label: '1 settimana', seconds: 604800 },
  { label: '1 mese', seconds: 2592000 },
] as const;
export const messageInput = z
  .object({
    user_id: userId,
    body: z.string().trim().max(2000),
    media_path: z.string().max(200).nullable().optional(),
    media_type: z.string().max(50).nullable().optional(),
    ttl: z
      .union([
        z.literal(0),
        z.literal(3600),
        z.literal(10800),
        z.literal(86400),
        z.literal(172800),
        z.literal(604800),
        z.literal(2592000),
      ])
      .default(0),
  })
  .refine((v) => v.body.length > 0 || v.media_path, 'Scrivi un messaggio o allega un file.');
const username = z.string().regex(/^[a-z0-9_.]{3,24}$/);
const securePassword = z
  .string()
  .min(8)
  .max(128)
  .regex(/[a-z]/, 'Inserisci almeno una lettera minuscola.')
  .regex(/[A-Z]/, 'Inserisci almeno una lettera maiuscola.')
  .regex(/[0-9]/, 'Inserisci almeno un numero.');
export const loginCredentials = z.object({
  email: z.email().max(254),
  password: z.string().min(1).max(128),
});
export const signupCredentials = loginCredentials.extend({
  password: securePassword,
  username,
  invite: z.string().trim().min(32).max(128),
});
export const passwordResetRequest = z.object({ email: z.email().max(254) });
export const mfaAction = z.discriminatedUnion('action', [
  z.object({ action: z.literal('enroll') }),
  z.object({
    action: z.literal('verify'),
    factorId: z.uuid(),
    code: z.string().regex(/^\d{6}$/),
  }),
  z.object({ action: z.literal('unenroll'), factorId: z.uuid() }),
]);
// Contratto nativo M0 (snake_case): l'app conserva i token e li rinnova solo via server.
export const nativeRefreshInput = z.object({ refresh_token: z.string().min(1).max(4096) });
export const nativeMfaInput = z.object({
  factor_id: z.uuid(),
  code: z.string().regex(/^\d{6}$/),
});
export const passwordUpdate = z
  .object({
    password: securePassword,
    confirmation: z.string().min(8).max(128),
  })
  .refine((value) => value.password === value.confirmation, {
    message: 'Le password non coincidono.',
    path: ['confirmation'],
  });
export function hashtags(text: string) {
  return [
    ...new Set(
      (text.toLocaleLowerCase('it').match(/#[\p{L}\p{N}_]+/gu) || []).map((t) => t.slice(1)),
    ),
  ];
}
export function fileKind(mime: string) {
  return [
    'image/jpeg',
    'image/png',
    'image/webp',
    'image/heic',
    'image/heif',
    'image/avif',
    'image/gif',
  ].includes(mime)
    ? 'image'
    : ['video/mp4', 'video/webm', 'video/quicktime'].includes(mime)
      ? 'video'
      : null;
}
export function isActive(post: { expires_at: string | null }, now = Date.now()) {
  return !post.expires_at || Date.parse(post.expires_at) > now;
}
export function initials(name: string) {
  return name
    .split(/\s+/)
    .map((s) => s[0])
    .join('')
    .slice(0, 2)
    .toUpperCase();
}
export function relativeTime(time: string, language: 'it' | 'en' = 'it') {
  const minutes = Math.max(0, Math.floor((Date.now() - Date.parse(time)) / 60000));
  return minutes < 1
    ? language === 'en'
      ? 'now'
      : 'ora'
    : minutes < 60
      ? `${minutes} min`
      : minutes < 1440
        ? `${Math.floor(minutes / 60)} h`
        : `${Math.floor(minutes / 1440)} ${language === 'en' ? 'd' : 'g'}`;
}

export function chatFileKind(mime: string) {
  return ['audio/webm', 'audio/ogg', 'audio/mp4'].includes(mime) ? 'audio' : fileKind(mime);
}
export function localMediaInfo(media: string, chat = false) {
  if (media.length > Math.ceil((LIMITS.file * 4) / 3) + 100)
    throw new Error('Il file supera 3 MB.');
  const match = /^data:([^;]+);base64,([A-Za-z0-9+/]+={0,2})$/.exec(media);
  if (!match || !(chat ? chatFileKind(match[1]) : fileKind(match[1])))
    throw new Error('Scegli un allegato locale entro 3 MB.');
  const encoded = match[2];
  const bytes =
    Math.floor((encoded.length * 3) / 4) -
    (encoded.endsWith('==') ? 2 : encoded.endsWith('=') ? 1 : 0);
  if (!bytes || bytes > LIMITS.file || encoded.length % 4)
    throw new Error('Il file supera 3 MB o non è valido.');
  return { mime: match[1], bytes };
}

const b64 = (max: number) =>
  z
    .string()
    .min(1)
    .max(max)
    .regex(/^[A-Za-z0-9+/]+={0,2}$/);
export const publicDeviceInput = z.object({
  id: userId,
  user_id: userId,
  label: z.string().min(1).max(60),
  public_key: z
    .object({
      kty: z.literal('EC'),
      crv: z.literal('P-256'),
      x: z.string().length(43),
      y: z.string().length(43),
      ext: z.boolean().optional(),
      key_ops: z.array(z.string()).max(0).optional(),
    })
    .strict(),
});
export const sealedInput = z.object({
  version: z.literal(1),
  context: z.object({
    id: userId,
    sender_id: userId,
    recipient_id: userId,
    expires_at: z.iso.datetime().nullable(),
    revision: z.number().int().nonnegative().optional(),
    retention: z.enum(['synced', 'device']),
  }),
  sender: publicDeviceInput,
  salt: b64(44),
  iv: b64(16),
  ciphertext: b64(13000),
  keys: z
    .record(userId, z.object({ iv: b64(16), ciphertext: b64(64) }))
    .refine((v) => Object.keys(v).length >= 2 && Object.keys(v).length <= 10),
});
export const groupSealedInput = z.object({
  version: z.literal(2),
  context: z
    .object({
      id: userId,
      sender_id: userId,
      group_id: userId,
      recipient_ids: z.array(userId).min(2).max(20),
      expires_at: z.null(),
      revision: z.number().int().nonnegative().optional(),
    })
    .refine(
      (value) =>
        new Set(value.recipient_ids).size === value.recipient_ids.length &&
        value.recipient_ids.join('\n') === [...value.recipient_ids].sort().join('\n') &&
        value.recipient_ids.includes(value.sender_id),
      'Elenco partecipanti non valido.',
    ),
  sender: publicDeviceInput,
  salt: b64(44),
  iv: b64(16),
  ciphertext: b64(13000),
  keys: z
    .record(userId, z.object({ iv: b64(16), ciphertext: b64(64) }))
    .refine((value) => Object.keys(value).length >= 2 && Object.keys(value).length <= 100),
});
export const encryptedGroupMessageInput = z
  .object({ id: userId, group_id: userId, encrypted: groupSealedInput })
  .refine(
    (value) =>
      value.id === value.encrypted.context.id &&
      value.group_id === value.encrypted.context.group_id,
    'Contesto cifrato non valido.',
  );
export const groupMessageReceiptInput = z.object({ messageId: userId, read: z.boolean() });
export const encryptedMessageInput = z.object({
  id: userId,
  user_id: userId,
  media_path: z.string().max(200).nullable().optional(),
  encrypted: sealedInput,
  ttl: z.union([
    z.literal(0),
    z.literal(3600),
    z.literal(10800),
    z.literal(86400),
    z.literal(172800),
    z.literal(604800),
    z.literal(2592000),
  ]),
});

export const noteInput = z.object({
  post_id: userId,
  body: z.string().trim().min(20).max(1200),
  sources: z
    .array(
      z
        .string()
        .trim()
        .max(500)
        .transform((value, ctx) => {
          try {
            const url = new URL(value);
            if (url.protocol !== 'https:' || url.username || url.password) throw new Error();
            return url.href;
          } catch {
            ctx.addIssue({ code: 'custom', message: 'Inserisci una fonte HTTPS valida.' });
            return z.NEVER;
          }
        }),
    )
    .min(1)
    .max(3),
});
export const noteReviewInput = z.object({
  note_id: userId,
  approve: z.boolean(),
  reason: z.string().trim().min(10).max(500),
});

export const circleInput = z.object({
  name: z.string().trim().min(1).max(60),
  description: z.string().trim().max(240),
  image_path: z.string().max(4_200_000).nullable(),
});
export const circleIdInput = z.object({ circle_id: userId });
export const circleInviteInput = circleIdInput.extend({ user_id: userId });
export const circleResponseInput = circleIdInput.extend({ accept: z.boolean() });
export const circleUpdateInput = circleIdInput.extend({
  name: z.string().trim().min(1).max(60),
  description: z.string().trim().max(240),
  image_path: z.string().max(4_200_000).nullable(),
});
export const circleMemberInput = circleIdInput.extend({ user_id: userId });
export const circleRoleInput = circleMemberInput.extend({ role: z.enum(['admin', 'member']) });
export const eventFields = {
  circle_id: userId.nullable(),
  title: z.string().trim().min(1).max(100),
  description: z.string().trim().max(1200),
  location: z.string().trim().max(160),
  starts_at: z.iso.datetime({ offset: true }),
  ends_at: z.iso.datetime({ offset: true }).nullable(),
  capacity: z.number().int().min(2).max(100).nullable(),
};
const eventEndsAfterStart = (value: { starts_at: string; ends_at: string | null }) =>
  !value.ends_at || value.ends_at > value.starts_at;
export const eventInput = z.object(eventFields).refine(eventEndsAfterStart, {
  message: 'La fine deve essere successiva all’inizio.',
  path: ['ends_at'],
});
export const eventDetailsInput = z
  .object({ event_id: userId, ...eventFields })
  .refine(eventEndsAfterStart, {
    message: 'La fine deve essere successiva all’inizio.',
    path: ['ends_at'],
  });
export const eventResponseInput = z.object({
  event_id: userId,
  response: z.enum(['going', 'maybe', 'declined']),
});
export const eventUpdateInput = z.object({
  event_id: userId,
  kind: z.enum(['comment', 'update']),
  body: z.string().trim().min(1).max(1200),
});
export const eventPhotoInput = z.object({
  event_id: userId,
  media_path: z.string().min(1).max(4_200_000),
  caption: z.string().trim().max(240),
});
export const eventPhotoIdInput = z.object({ photo_id: userId });

export const digestPreferenceInput = z
  .object({
    enabled: z.boolean(),
    frequency: z.enum(['daily', 'weekly']),
    time_slot: z.number().int().min(0).max(23),
    timezone: z.enum(['Europe/Rome', 'UTC']),
    channel: z.enum(['in_app', 'email']),
    email_consent: z.boolean(),
  })
  .refine((value) => value.channel !== 'email' || value.email_consent, {
    message: 'L’email richiede un consenso separato.',
    path: ['email_consent'],
  });
export const digestSourceInput = z.object({
  source_type: z.enum(['circle', 'person', 'topic']),
  source_id: z.string().trim().min(1).max(120),
  enabled: z.boolean(),
});

export const postIdInput = z.object({ post_id: userId });
export const collaboratorInput = z.object({ post_id: userId, user_id: userId });
export const collaborationResponseInput = z.object({ post_id: userId, accept: z.boolean() });
export const collaboratorPermissionInput = collaboratorInput.extend({
  can_media: z.boolean(),
  can_caption: z.boolean(),
  can_update: z.boolean(),
});
export const albumItemInput = z.object({
  post_id: userId,
  media_path: z.string().min(1).max(4_200_000),
  caption: z.string().trim().max(240),
});
export const albumItemIdInput = z.object({ item_id: userId });

export const REACTIONS = ['❤️', '😂', '👍', '👎', '😠', '🎉', '😮', '🙏'] as const;
export const reactionInput = z.object({
  target_type: z.enum(['post', 'comment', 'message']),
  target_id: userId,
  emoji: z.enum(REACTIONS).nullable(),
});
export const commentInput = z.object({
  post_id: userId,
  body: z.string().trim().min(1).max(1000),
  parent_id: userId.nullable().optional(),
  quote: z.string().trim().max(180).optional(),
});
export const mentionPreferenceInput = z.object({ enabled: z.boolean() });
export const explorePreferenceInput = z.object({
  section: z.enum(['contacts', 'hashtags', 'people']),
  hidden: z.boolean(),
});
export const shareInput = z.object({
  target_type: z.enum(['post', 'comment']),
  target_id: userId,
  destination_type: z.enum(['chat', 'circle']),
  destination_id: userId,
  note: z.string().trim().max(280),
});

export const chatSettingsInput = z.object({
  user_id: userId,
  temporary: z.boolean(),
  duration: z.union([
    z.literal(3600),
    z.literal(10800),
    z.literal(86400),
    z.literal(172800),
    z.literal(604800),
    z.literal(2592000),
  ]),
});
export const receiptInput = z.object({
  message_id: userId,
  revision: z.number().int().nonnegative(),
  read: z.boolean(),
});
export const editMessageInput = z.object({
  message_id: userId,
  encrypted: sealedInput,
  media_path: z.string().max(200).nullable(),
});
export const deleteMessageInput = z.object({ message_id: userId, everyone: z.boolean() });
export const chatGroupActionInput = z.discriminatedUnion('action', [
  z.object({ action: z.literal('create'), name: z.string().trim().min(1).max(60) }),
  z.object({ action: z.literal('invite'), groupId: userId, userId }),
  z.object({ action: z.literal('respond'), groupId: userId, accept: z.boolean() }),
  z.object({
    action: z.literal('rename'),
    groupId: userId,
    name: z.string().trim().min(1).max(60),
  }),
  z.object({ action: z.literal('remove'), groupId: userId, userId }),
  z.object({
    action: z.literal('role'),
    groupId: userId,
    userId,
    role: z.enum(['admin', 'member']),
  }),
  z.object({ action: z.literal('leave'), groupId: userId }),
]);
