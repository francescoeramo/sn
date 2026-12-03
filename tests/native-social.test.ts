import { generateKeyPairSync } from 'node:crypto';
import { beforeEach, expect, it, vi } from 'vitest';
import { NextRequest } from 'next/server';

const fixture = vi.hoisted(() => ({
  mfa: false,
  personAvailable: true,
  albumAvailable: true,
  circleActive: true,
  chatDevice: null as { public_key: object } | null,
  avatar: null as { jpeg: string } | null,
  albumOwner: 'native-user',
  queryTable: '',
  rowsByTable: {} as Record<string, object[]>,
  eventAvailable: true,
  groupAvailable: true,
  story: { id: '00000000-0000-4000-8000-000000000010', author_id: 'friend' } as {
    id: string;
    author_id: string;
  } | null,
  asset: { path: 'native-user/photo', mime: 'image/jpeg' } as { path: string; mime: string } | null,
  calls: [] as string[],
  rpc: vi.fn<(name: string, args: object) => Promise<{ data: null; error: null }>>(async () => ({ data: null, error: null })),
  rows: [] as { id: string; created_at: string; parent_id?: string; body?: string }[],
  queryCalls: [] as [string, ...unknown[]][],
  identity: { db: {}, user: { id: 'native-user' }, profile: { id: 'native-user' } },
}));
vi.mock('@/lib/server/supabase', async (importOriginal) => {
  const original = await importOriginal<typeof import('@/lib/server/supabase')>();
  const query = {
    select: () => query,
    not: () => query,
    upsert: (value: object) => {
      fixture.queryCalls.push(['upsert', value]);
      if (fixture.queryTable === 'chat_devices') fixture.chatDevice = value as { public_key: object };
      return query;
    },
    delete: () => query,
    update: (value: object) => {
      fixture.queryCalls.push(['update', value]);
      return query;
    },
    single: async () => ({
      data: { id: 'native-user', username: 'fixture', display_name: 'Nome', bio: '' },
      error: null,
    }),
    maybeSingle: async () => ({
      data:
        fixture.queryTable === 'profiles'
          ? fixture.personAvailable
            ? {
                id: '00000000-0000-4000-8000-000000000020',
                username: 'fixture',
                display_name: 'Nome',
                bio: '',
                is_private: true,
              }
            : null
          : fixture.queryTable === 'events' ? fixture.eventAvailable ? { title: 'Evento sintetico' } : null
            : fixture.queryTable === 'chat_group_members' ? fixture.groupAvailable ? { group_id: fixture.story!.id } : null
            : fixture.queryTable === 'chat_groups' ? { name: 'Gruppo sintetico' }
            : fixture.queryTable === 'comments' ? fixture.rowsByTable.comments?.[0] ?? null
            : fixture.queryTable === 'chat_devices' ? fixture.chatDevice
            : fixture.queryTable === 'profile_avatars' ? fixture.avatar
            : fixture.queryTable === 'circle_members' ? fixture.circleActive ? { circle_id: fixture.story!.id } : null
            : fixture.queryTable === 'collaborative_posts'
            ? fixture.albumAvailable ? { album_closed_at: null, owner_id: fixture.albumOwner } : null
            : fixture.queryTable === 'posts'
            ? fixture.story
            : fixture.queryTable === 'reactions' ? { emoji: '👍' } : fixture.asset,
      error: null,
    }),
    lt: (key: string, value: string) => {
      fixture.queryCalls.push(['lt', key, value]);
      return query;
    },
    eq: (key: string, value: string) => {
      fixture.queryCalls.push(['eq', key, value]);
      return query;
    },
    in: (key: string, value: unknown[]) => {
      fixture.queryCalls.push(['in', key, value]);
      return query;
    },
    gt: (key: string, value: string) => {
      fixture.queryCalls.push(['gt', key, value]);
      return query;
    },
    is: (key: string, value: null) => {
      fixture.queryCalls.push(['is', key, value]);
      return query;
    },
    or: (filter: string) => {
      fixture.queryCalls.push(['or', filter]);
      return query;
    },
    order: (key: string, options: object) => {
      fixture.queryCalls.push(['order', key, options]);
      return query;
    },
    textSearch: (key: string, value: string, options: object) => {
      fixture.queryCalls.push(['textSearch', key, value, options]);
      return query;
    },
    limit: (count: number) => {
      fixture.queryCalls.push(['limit', count]);
      return query;
    },
    then: (resolve: (value: { data: object[]; error: null }) => unknown) =>
      Promise.resolve({ data: fixture.rowsByTable[fixture.queryTable] ?? fixture.rows, error: null }).then(resolve),
  };
  fixture.identity.db = {
    from: (table: string) => {
      fixture.queryTable = table;
      return query;
    },
    rpc: fixture.rpc,
    storage: {
      from: () => ({
        download: async () => ({ data: new Blob(['photo'], { type: 'image/jpeg' }), error: null }),
      }),
    },
  };
  return {
    ...original,
    identity: async () => {
      throw new Error('Cookie fallback forbidden');
    },
    identityFrom: async (request: NextRequest) => {
      fixture.calls.push('identityFrom');
      if (original.requireBearer(request) !== 'valid') throw new original.ApiError('Invalid', 401);
      if (fixture.mfa) throw new original.ApiError('MFA', 403, 'mfa_required');
      return fixture.identity;
    },
  };
});
vi.mock('@/lib/server/social', () => ({
  mutate: vi.fn(async () => ({ ok: true })),
  snapshot: vi.fn(),
  exportData: vi.fn(),
  deleteAccount: vi.fn(),
  savedPage: vi.fn(async () => ({ posts: [], nextCursor: null })),
  setBookmark: vi.fn(),
}));
import { GET, POST } from '@/app/api/[...path]/route';
import { mutate, savedPage, setBookmark } from '@/lib/server/social';

function post(
  route: string,
  token?: string,
  data: object = { body: 'Ciao', kind: 'post', media_path: null, alt: '' },
) {
  return POST(
    new NextRequest(`https://sn.test/api/${route}`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        cookie: 'valid-web-session',
        ...(token ? { authorization: token } : {}),
      },
      body: JSON.stringify(data),
    }),
    { params: Promise.resolve({ path: route.split('/') }) },
  );
}
function get(route: string, token: string) {
  return GET(
    new NextRequest(`https://sn.test/api/${route}`, {
      headers: { authorization: token, cookie: 'valid-web-session' },
    }),
    { params: Promise.resolve({ path: route.split('?')[0].split('/') }) },
  );
}
beforeEach(() => {
  fixture.mfa = false;
  fixture.rowsByTable = {};
  fixture.eventAvailable = true;
  fixture.groupAvailable = true;
  fixture.personAvailable = true;
  fixture.albumAvailable = true;
  fixture.circleActive = true;
  fixture.chatDevice = null;
  fixture.identity.user.id = 'native-user';
  fixture.avatar = null;
  fixture.albumOwner = 'native-user';
  fixture.story = { id: '00000000-0000-4000-8000-000000000010', author_id: 'friend' };
  fixture.asset = { path: 'native-user/photo', mime: 'image/jpeg' };
  fixture.calls.length = 0;
  fixture.rpc.mockClear();
  fixture.queryCalls.length = 0;
  fixture.rows = [];
  vi.mocked(mutate).mockClear();
});
it('native bootstrap requires bearer without cookie fallback and keeps private response headers', async () => {
  const missing = await GET(
    new NextRequest('https://sn.test/api/native/bootstrap', {
      headers: { cookie: 'valid-web-session' },
    }),
    { params: Promise.resolve({ path: ['native', 'bootstrap'] }) },
  );
  expect(missing.status).toBe(401);
  expect(fixture.calls).toEqual([]);
  const response = await get('native/bootstrap', 'Bearer valid');
  expect(response.status).toBe(200);
  expect(response.headers.get('cache-control')).toContain('no-store');
  expect(response.headers.get('set-cookie')).toBeNull();
  expect(response.headers.get('access-control-allow-origin')).toBeNull();
  expect((await get('native/bootstrap', 'Bearer bad')).status).toBe(401);
  fixture.mfa = true;
  expect((await get('native/bootstrap', 'Bearer valid')).status).toBe(403);
});

it.each(['native/post', 'native/upload', 'native/story', 'native/story/view'])(
  '%s requires bearer even with a cookie',
  async (route) => {
    expect((await post(route)).status).toBe(401);
    expect(fixture.calls).toEqual([]);
    expect(mutate).not.toHaveBeenCalled();
  },
);
it.each(['native/post', 'native/upload', 'native/story', 'native/story/view'])(
  '%s rejects invalid bearer and missing MFA',
  async (route) => {
    expect((await post(route, 'Bearer bad')).status).toBe(401);
    fixture.mfa = true;
    expect((await post(route, 'Bearer valid')).status).toBe(403);
    expect(mutate).not.toHaveBeenCalled();
  },
);
it('native post uses the verified identity and shared mutation without Origin', async () => {
  const response = await post('native/post', 'Bearer valid');
  expect(response.status).toBe(200);
  expect(mutate).toHaveBeenCalledWith(
    expect.objectContaining({ type: 'post', body: 'Ciao' }),
    false,
    fixture.identity,
  );
  expect(response.headers.get('set-cookie')).toBeNull();
  expect(response.headers.get('access-control-allow-origin')).toBeNull();
  expect(response.headers.get('cache-control')).toContain('no-store');
});
it('native post rejects stories and malformed input', async () => {
  expect(
    (
      await post('native/post', 'Bearer valid', {
        body: '',
        kind: 'story',
        media_path: 'path',
        alt: '',
      })
    ).status,
  ).toBe(400);
  expect(
    (
      await post('native/post', 'Bearer valid', {
        body: 'x'.repeat(2201),
        kind: 'post',
        media_path: null,
        alt: '',
      })
    ).status,
  ).toBe(400);
  expect(mutate).not.toHaveBeenCalled();
});
it.each(['action', 'upload', 'native/anything'])('%s retains Origin protection', async (route) => {
  expect((await post(route, 'Bearer valid')).status).toBe(403);
  expect(mutate).not.toHaveBeenCalled();
});
it('native upload retains multipart validation', async () => {
  expect((await post('native/upload', 'Bearer valid')).status).toBe(415);
});
it.each([
  'profile/posts',
  'posts?before=2026-10-23T12%3A00%3A00Z',
  'media?path=00000000-0000-4000-8000-000000000001%2F00000000-0000-4000-8000-000000000002',
])('%s supports bearer reads and rejects invalid credentials', async (route) => {
  expect((await get(route, 'Bearer valid')).status).toBe(200);
  expect((await get(route, 'Bearer bad')).status).toBe(401);
  fixture.mfa = true;
  expect((await get(route, 'Bearer valid')).status).toBe(403);
});

it('native post preserves and validates the shared content warning contract', async () => {
  const data = {
    body: 'Contenuto',
    kind: 'post',
    media_path: null,
    alt: '',
    content_warning: '  Tema sensibile  ',
  };
  expect((await post('native/post', 'Bearer valid', data)).status).toBe(200);
  expect(mutate).toHaveBeenCalledWith(
    expect.objectContaining({ type: 'post', content_warning: 'Tema sensibile' }),
    false,
    fixture.identity,
  );
  vi.mocked(mutate).mockClear();
  expect(
    (await post('native/post', 'Bearer valid', { ...data, content_warning: 'x'.repeat(161) }))
      .status,
  ).toBe(400);
  expect(mutate).not.toHaveBeenCalled();
});

it('own profile archive binds the author to the verified user and excludes circle posts', async () => {
  const response = await get('profile/posts?id=someone-else', 'Bearer valid');
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual({ posts: [], nextCursor: null });
  expect(fixture.queryCalls).toEqual(
    expect.arrayContaining([
      ['eq', 'author_id', 'native-user'],
      ['eq', 'kind', 'post'],
      ['is', 'circle_links', null],
      ['order', 'created_at', { ascending: false }],
      ['order', 'id', { ascending: false }],
      ['limit', 41],
    ]),
  );
  expect(
    fixture.queryCalls.some(
      ([op, value]) => op === 'or' && String(value).startsWith('expires_at.is.null,expires_at.gt.'),
    ),
  ).toBe(true);
  expect(response.headers.get('cache-control')).toContain('no-store');
  expect(response.headers.get('set-cookie')).toBeNull();
});

it('own profile cursor breaks timestamp ties and uses a lookahead row', async () => {
  const created_at = '2026-10-24T09:00:00.123456+00:00';
  fixture.rows = Array.from({ length: 41 }, (_, i) => ({
    id: `00000000-0000-4000-8000-${String(100 - i).padStart(12, '0')}`,
    created_at,
  }));
  const first = await (await get('profile/posts', 'Bearer valid')).json();
  expect(first.posts).toHaveLength(40);
  expect(first.nextCursor).toEqual({ created_at, post_id: fixture.rows[39].id });
  expect(first.posts.at(-1).id).not.toBe(fixture.rows[40].id);
  const query = new URLSearchParams({ before: created_at, post_id: first.nextCursor.post_id });
  fixture.rows = [fixture.rows[40]];
  const second = await (await get(`profile/posts?${query}`, 'Bearer valid')).json();
  expect(second.posts).toHaveLength(1);
  expect(second.nextCursor).toBeNull();
  expect(fixture.queryCalls).toContainEqual([
    'or',
    `created_at.lt.${created_at},and(created_at.eq.${created_at},id.lt.${first.nextCursor.post_id})`,
  ]);
});

it.each([
  'before=2026-10-24T09%3A00%3A00Z',
  'post_id=00000000-0000-4000-8000-000000000001',
  'before=invalid&post_id=00000000-0000-4000-8000-000000000001',
  'before=2026-10-24T09%3A00%3A00Z&post_id=invalid',
])('own profile rejects malformed or incomplete cursor: %s', async (query) => {
  expect((await get(`profile/posts?${query}`, 'Bearer valid')).status).toBe(400);
  expect(fixture.queryCalls).toHaveLength(0);
});

it('exactly 40 profile posts have no next page without a lookahead row', async () => {
  fixture.rows = Array.from({ length: 40 }, (_, i) => ({
    id: String(i),
    created_at: '2026-10-24T09:00:00Z',
  }));
  const page = await (await get('profile/posts', 'Bearer valid')).json();
  expect(page.posts).toHaveLength(40);
  expect(page.nextCursor).toBeNull();
});

it('feed accepts a validated timestamp/id cursor without dropping timestamp ties', async () => {
  const before = '2026-10-24T09:00:00.123456+00:00';
  const post_id = '00000000-0000-4000-8000-000000000046';
  fixture.rows = Array.from({ length: 40 }, (_, i) => ({
    id: `00000000-0000-4000-8000-${String(45 - i).padStart(12, '0')}`,
    created_at: before,
  }));
  const query = new URLSearchParams({ before, post_id });
  const response = await get(`posts?${query}`, 'Bearer valid');
  expect(response.status).toBe(200);
  expect(fixture.queryCalls).toContainEqual([
    'or',
    `created_at.lt.${before},and(created_at.eq.${before},id.lt.${post_id})`,
  ]);
  expect(fixture.queryCalls).not.toContainEqual(['lt', 'created_at', before]);
  expect(fixture.queryCalls).toContainEqual(['order', 'id', { ascending: false }]);
  const page = await response.json();
  expect(page.nextCursor).toBe(before);
  expect(page.nextPostId).toBe(fixture.rows[39].id);
});

it('feed retains the timestamp-only web contract and rejects invalid tie-breakers', async () => {
  const before = '2026-10-24T09:00:00Z';
  expect((await get(`posts?before=${before}`, 'Bearer valid')).status).toBe(200);
  expect(fixture.queryCalls).toContainEqual(['lt', 'created_at', before]);
  fixture.queryCalls.length = 0;
  expect((await get(`posts?before=${before}&post_id=invalid`, 'Bearer valid')).status).toBe(400);
  expect(fixture.queryCalls).toHaveLength(0);
});

it('native stories requires bearer/MFA even with cookies and rejects incomplete or unsafe cursors', async () => {
  const missing = await GET(
    new NextRequest('https://sn.test/api/native/stories', {
      headers: { cookie: 'valid-web-session' },
    }),
    { params: Promise.resolve({ path: ['native', 'stories'] }) },
  );
  expect(missing.status).toBe(401);
  expect(fixture.calls).toEqual([]);
  expect((await get('native/stories', 'Bearer bad')).status).toBe(401);
  fixture.mfa = true;
  expect((await get('native/stories', 'Bearer valid')).status).toBe(403);
  fixture.mfa = false;
  fixture.personAvailable = true;
  fixture.albumAvailable = true;
  fixture.albumOwner = 'native-user';
  for (const query of [
    'before=bad',
    'post_id=00000000-0000-4000-8000-000000000001',
    'before=2026-10-27T10:00:00Z&post_id=bad',
  ]) {
    expect((await get('native/stories?' + query, 'Bearer valid')).status).toBe(400);
  }
  const response = await get('native/stories', 'Bearer valid');
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual({ stories: [], nextCursor: null });
  expect(response.headers.get('cache-control')).toBe('private, no-store');
  expect(response.headers.get('set-cookie')).toBeNull();
  expect(response.headers.get('access-control-allow-origin')).toBeNull();
});

it('native story checks owned JPEG and delegates only its photo contract', async () => {
  const data = {
    body: '😀'.repeat(64),
    kind: 'story',
    media_path: 'native-user/photo',
    alt: 'Foto',
    content_warning: ' Avviso ',
  };
  const response = await post('native/story', 'Bearer valid', data);
  expect(response.status).toBe(200);
  expect(response.headers.get('cache-control')).toContain('no-store');
  expect(fixture.queryCalls).toContainEqual(['eq', 'owner_id', 'native-user']);
  expect(fixture.queryCalls).toContainEqual(['eq', 'path', data.media_path]);
  expect(mutate).toHaveBeenCalledWith(
    { ...data, type: 'post', content_warning: 'Avviso' },
    false,
    fixture.identity,
  );
  vi.mocked(mutate).mockClear();
  for (const change of [
    { body: '😀'.repeat(65) },
    { content_warning: 'x'.repeat(161) },
    { kind: 'post' },
    { media_path: null },
    { media: [{ media_path: 'another', alt: '', caption: '' }] },
    { circle_ids: ['00000000-0000-4000-8000-000000000001'] },
  ]) {
    expect((await post('native/story', 'Bearer valid', { ...data, ...change })).status).toBe(400);
  }
  for (const asset of [null, { path: data.media_path, mime: 'audio/mp4' }]) {
    fixture.asset = asset;
    expect((await post('native/story', 'Bearer valid', data)).status).toBe(400);
  }
  expect(mutate).not.toHaveBeenCalled();
});

it('native story accepts MP4 from the same verified ownership query', async () => {
  fixture.asset = { path: 'native-user/video', mime: 'video/mp4' };
  expect(
    (
      await post('native/story', 'Bearer valid', {
        body: '',
        kind: 'story',
        media_path: fixture.asset.path,
        alt: '',
      })
    ).status,
  ).toBe(200);
});
it('view receipt derives the viewer, checks active visibility and ignores own stories', async () => {
  const story_id = fixture.story!.id;
  expect(
    (await post('native/story/view', 'Bearer valid', { story_id, viewer_id: 'forged' })).status,
  ).toBe(200);
  expect(mutate).toHaveBeenCalledWith({ type: 'view-story', story_id }, false, fixture.identity);
  expect(fixture.queryCalls).toContainEqual(['eq', 'kind', 'story']);
  expect(fixture.queryCalls.some(([op, column]) => op === 'gt' && column === 'expires_at')).toBe(
    true,
  );
  vi.mocked(mutate).mockClear();
  fixture.story!.author_id = 'native-user';
  expect((await post('native/story/view', 'Bearer valid', { story_id })).status).toBe(200);
  expect(mutate).not.toHaveBeenCalled();
  fixture.story = null;
  expect((await post('native/story/view', 'Bearer valid', { story_id })).status).toBe(404);
  expect((await post('native/story/view', 'Bearer valid', { story_id: 'bad' })).status).toBe(400);
});
it('viewer list is owner gated, private, finite and validates the complete cursor', async () => {
  const id = fixture.story!.id;
  const route = 'native/story/viewers?story_id=' + id;
  const response = await get(route, 'Bearer valid');
  expect(response.status).toBe(200);
  expect(response.headers.get('cache-control')).toContain('no-store');
  expect(fixture.queryCalls).toContainEqual(['eq', 'author_id', 'native-user']);
  expect(fixture.queryCalls).toContainEqual(['eq', 'story_id', id]);
  expect(fixture.queryCalls).toContainEqual(['limit', 41]);
  expect((await get(route, 'Bearer bad')).status).toBe(401);
  fixture.mfa = true;
  expect((await get(route, 'Bearer valid')).status).toBe(403);
  fixture.mfa = false;
  fixture.personAvailable = true;
  fixture.albumAvailable = true;
  fixture.albumOwner = 'native-user';
  for (const query of ['&before=bad', '&viewer_id=bad', '&before=2026-11-21T00:00:00Z']) {
    expect((await get(route + query, 'Bearer valid')).status).toBe(400);
  }
  fixture.story = null;
  expect((await get(route, 'Bearer valid')).status).toBe(404);
});

it('single story visibility check requires bearer and current RLS visibility', async () => {
  const route = 'native/story?story_id=' + fixture.story!.id;
  expect((await get(route, 'Bearer valid')).status).toBe(200);
  expect((await get(route, 'Bearer bad')).status).toBe(401);
  fixture.story = null;
  expect((await get(route, 'Bearer valid')).status).toBe(404);
});

it('native profile GET and POST reject cookies, invalid bearer and insufficient MFA', async () => {
  for (const token of [undefined, 'Bearer bad']) {
    expect((await post('native/profile', token, { display_name: 'Nome', bio: '' })).status).toBe(
      401,
    );
    expect((await get('native/profile', token ?? '')).status).toBe(401);
  }
  fixture.mfa = true;
  expect((await get('native/profile', 'Bearer valid')).status).toBe(403);
  expect(
    (await post('native/profile', 'Bearer valid', { display_name: 'Nome', bio: '' })).status,
  ).toBe(403);
  expect(fixture.queryCalls).toEqual([]);
});
it('native profile changes only caller text, normalizes it and returns private data', async () => {
  const response = await post('native/profile', 'Bearer valid', {
    display_name: ' Nome ',
    bio: ' Ciao ',
  });
  expect(response.status).toBe(200);
  expect(response.headers.get('cache-control')).toContain('no-store');
  expect(response.headers.get('set-cookie')).toBeNull();
  expect(fixture.queryCalls).toEqual([
    ['update', { display_name: 'Nome', bio: 'Ciao' }],
    ['eq', 'id', 'native-user'],
  ]);
  fixture.queryCalls.length = 0;
  expect((await get('native/profile', 'Bearer valid')).status).toBe(200);
  expect(fixture.queryCalls).toEqual([['eq', 'id', 'native-user']]);
});
it('native profile rejects invalid text and extra privilege or privacy fields', async () => {
  for (const input of [
    { display_name: ' ', bio: '' },
    { display_name: 'x'.repeat(61), bio: '' },
    { display_name: 'Nome', bio: 'x'.repeat(301) },
    { display_name: 'Nome' },
    { display_name: 'Nome', bio: '', id: 'other' },
    { display_name: 'Nome', bio: '', is_private: false },
    { display_name: 'Nome', bio: '', connections_visibility: 'everyone' },
    { display_name: 'Nome', bio: '', is_moderator: true },
  ])
    expect((await post('native/profile', 'Bearer valid', input)).status).toBe(400);
  expect(fixture.queryCalls).toEqual([]);
});

const personId = '00000000-0000-4000-8000-000000000020';
it('visited profile routes require bearer, MFA, valid target and no-store', async () => {
  for (const path of ['native/person', 'native/person/posts']) {
    expect((await get(`${path}?id=${personId}`, '')).status).toBe(401);
    expect((await get(`${path}?id=${personId}`, 'Bearer invalid')).status).toBe(401);
    expect((await get(`${path}?id=invalid`, 'Bearer valid')).status).toBe(400);
    fixture.mfa = true;
    expect((await get(`${path}?id=${personId}`, 'Bearer valid')).status).toBe(403);
    fixture.mfa = false;
    const response = await get(`${path}?id=${personId}`, 'Bearer valid');
    expect(response.status).toBe(200);
    expect(response.headers.get('cache-control')).toContain('no-store');
  }
});
it('unavailable profiles stop the visited timeline before posts are queried', async () => {
  fixture.personAvailable = false;
  for (const path of ['native/person', 'native/person/posts']) {
    expect((await get(`${path}?id=${personId}`, 'Bearer valid')).status).toBe(404);
    expect(fixture.queryTable).toBe('profiles');
  }
});
it('visited timeline scopes author, excludes stories/circles and preserves tied-date pagination', async () => {
  fixture.rows = Array.from({ length: 41 }, (_, index) => ({
    id: `00000000-0000-4000-8000-${String(100 - index).padStart(12, '0')}`,
    created_at: '2026-11-26T12:00:00.000Z',
  }));
  const page = await (await get(`native/person/posts?id=${personId}`, 'Bearer valid')).json();
  expect(page.posts).toHaveLength(40);
  expect(page.nextCursor.post_id).toBe(fixture.rows[39].id);
  expect(fixture.queryCalls).toContainEqual(['eq', 'author_id', personId]);
  expect(fixture.queryCalls).toContainEqual(['eq', 'kind', 'post']);
  expect(fixture.queryCalls).toContainEqual(['is', 'circle_links', null]);
  expect(fixture.queryCalls).toContainEqual(['limit', 41]);
  const query = new URLSearchParams({
    id: personId,
    before: page.nextCursor.created_at,
    post_id: page.nextCursor.post_id,
  });
  await get(`native/person/posts?${query}`, 'Bearer valid');
  expect(fixture.queryCalls).toContainEqual([
    'or',
    `created_at.lt.${page.nextCursor.created_at},and(created_at.eq.${page.nextCursor.created_at},id.lt.${page.nextCursor.post_id})`,
  ]);
});

it('native relationships restrict bearer/MFA, target UUID and action body without cookie/Origin fallback', async () => {
  for (const path of ['native/relationship', 'native/requests']) {
    for (const token of ['', 'Bearer invalid'])
      expect((await get(`${path}?id=${personId}`, token)).status).toBe(401);
    fixture.mfa = true;
    expect((await get(`${path}?id=${personId}`, 'Bearer valid')).status).toBe(403);
    fixture.mfa = false;
  }
  expect((await get('native/relationship?id=invalid', 'Bearer valid')).status).toBe(400);
  expect((await get('native/requests?before=invalid', 'Bearer valid')).status).toBe(400);
  for (const token of [undefined, 'Bearer invalid'])
    expect(
      (await post('native/relationship', token, { target_id: personId, action: 'follow' })).status,
    ).toBe(401);
  fixture.mfa = true;
  expect(
    (await post('native/relationship', 'Bearer valid', { target_id: personId, action: 'follow' }))
      .status,
  ).toBe(403);
  fixture.mfa = false;
  for (const action of ['profile', 'message', 'toggle'])
    expect(
      (await post('native/relationship', 'Bearer valid', { target_id: personId, action })).status,
    ).toBe(400);
  expect(
    (
      await post('native/relationship', 'Bearer valid', {
        target_id: personId,
        action: 'follow',
        follower_id: 'other',
      })
    ).status,
  ).toBe(400);
  const response = await get(`native/relationship?id=${personId}`, 'Bearer valid');
  expect(response.status).toBe(200);
  expect(response.headers.get('cache-control')).toContain('no-store');
});

it('passes ordered carousel and collaboration invitations to the authenticated domain', async () => {
  const media = [
    { media_path: 'native-user/a', alt: 'Prima', caption: 'A' },
    { media_path: 'native-user/b', alt: 'Seconda', caption: 'B' },
  ];
  const collaborators = ['00000000-0000-4000-8000-000000000020'];
  expect(
    (
      await post('native/post', 'Bearer valid', {
        body: '',
        kind: 'post',
        media_path: null,
        alt: '',
        media,
        collaborators,
      })
    ).status,
  ).toBe(200);
  expect(mutate).toHaveBeenCalledWith(
    expect.objectContaining({ media, collaborators, type: 'post' }),
    false,
    fixture.identity,
  );
});
it('rejects a poll with carousel media before any write', async () => {
  expect(
    (
      await post('native/post', 'Bearer valid', {
        body: 'Domanda?',
        kind: 'post',
        media_path: null,
        alt: '',
        poll: { options: ['Uno', 'Due'], duration: null },
        media: [{ media_path: 'native-user/a', alt: '', caption: '' }],
      })
    ).status,
  ).toBe(400);
  expect(mutate).not.toHaveBeenCalled();
});
it('accepts polls without expiry and rejects duplicate collaborators', async () => {
  const data = {
    body: 'Domanda?',
    kind: 'post',
    media_path: null,
    alt: '',
    poll: { options: ['Uno', 'Due'], duration: null },
  };
  expect((await post('native/post', 'Bearer valid', data)).status).toBe(200);
  vi.mocked(mutate).mockClear();
  expect(
    (
      await post('native/post', 'Bearer valid', {
        ...data,
        poll: undefined,
        collaborators: [
          '00000000-0000-4000-8000-000000000020',
          '00000000-0000-4000-8000-000000000020',
        ],
      })
    ).status,
  ).toBe(400);
  expect(mutate).not.toHaveBeenCalled();
});

it('accepts ten complete Unicode photo captions above 24 KB only on native publishing', async () => {
  const media = Array.from({ length: 10 }, (_, index) => ({
    media_path: `native-user/${index}`,
    alt: 'Foto',
    caption: '界'.repeat(2200),
  }));
  expect(
    (
      await post('native/post', 'Bearer valid', {
        body: 'Carousel',
        kind: 'post',
        media_path: null,
        alt: '',
        media,
      })
    ).status,
  ).toBe(200);
  vi.mocked(mutate).mockClear();
  expect(
    (
      await post('native/post', 'Bearer valid', {
        body: 'Post',
        kind: 'post',
        media_path: null,
        alt: '',
        padding: 'x'.repeat(192_000),
      })
    ).status,
  ).toBe(413);
  expect(
    (
      await post('native/profile', 'Bearer valid', {
        display_name: 'Nome',
        bio: '',
        padding: 'x'.repeat(24_000),
      })
    ).status,
  ).toBe(413);
  expect(mutate).not.toHaveBeenCalled();
});

it('requires bearer authentication and rejects incomplete comment cursors', async () => {
  const id = '00000000-0000-4000-8000-000000000010';
  expect((await get(`native/post/comments?id=${id}`, '')).status).toBe(401);
  expect((await get(`native/post/comments?id=${id}&comment_id=${id}`, 'Bearer valid')).status).toBe(400);
  fixture.story = null;
  expect((await get(`native/post/comments?id=${id}`, 'Bearer valid')).status).toBe(404);
  expect(fixture.queryCalls).not.toContainEqual(['eq', 'post_id', id]);
});

it('paginates visible comments with an id tie-breaker', async () => {
  const id = '00000000-0000-4000-8000-000000000010';
  const date = '2026-11-26T12:00:00.000Z';
  fixture.rows = Array.from({ length: 41 }, (_, index) => ({
    created_at: date,
    id: `00000000-0000-4000-8000-${String(41 - index).padStart(12, '0')}`,
  }));
  const response = await get(`native/post/comments?id=${id}`, 'Bearer valid');
  expect(response.status).toBe(200);
  expect(response.headers.get('cache-control')).toContain('no-store');
  const page = await response.json();
  expect(page.comments).toHaveLength(40);
  expect(page.nextCursor).toEqual({ created_at: date, comment_id: fixture.rows[39].id });
  expect(fixture.queryCalls).toContainEqual(['eq', 'post_id', id]);
  const cursor = new URLSearchParams({ id, before: date, comment_id: fixture.rows[39].id });
  await get(`native/post/comments?${cursor}`, 'Bearer valid');
  expect(fixture.queryCalls).toContainEqual([
    'or', `created_at.lt.${date},and(created_at.eq.${date},id.lt.${fixture.rows[39].id})`,
  ]);
});

it('returns reply context only for parents returned by the caller-scoped query', async () => {
  const postId = fixture.story!.id;
  const created_at = '2026-12-03T11:00:00Z';
  fixture.rows = [
    { id: postId, created_at, parent_id: personId },
    { id: personId, created_at, body: 'Visible parent' },
    { id: 'hidden-reply', created_at, parent_id: 'missing-parent' },
  ];
  const response = await get(`native/post/comments?id=${postId}`, 'Bearer valid');
  expect(response.status).toBe(200);
  const { comments } = await response.json();
  expect(comments[0].parent).toEqual({ id: personId, body: 'Visible parent' });
  expect(comments[2].parent).toBeNull();
  expect(comments[2]).not.toHaveProperty('parent_id');
  expect(fixture.queryCalls).toContainEqual(['in', 'id', [personId, 'missing-parent']]);
  expect(fixture.queryCalls.filter(([method, field]) => method === 'eq' && field === 'post_id'))
    .toEqual([['eq', 'post_id', postId], ['eq', 'post_id', postId]]);
});

it('accepts native comments and replies on a visible ordinary post', async () => {
  const route = 'native/post/comments';
  const post_id = fixture.story!.id;
  const data = { post_id, body: '  Ciao  ' };
  expect((await post(route, undefined, data)).status).toBe(401);
  fixture.mfa = true;
  expect((await post(route, 'Bearer valid', data)).status).toBe(403);
  fixture.mfa = false;
  expect((await post(route, 'Bearer valid', { ...data, author_id: post_id })).status).toBe(400);
  expect((await post(route, 'Bearer valid', { ...data, body: ' ' })).status).toBe(400);
  expect((await post(route, 'Bearer valid', { ...data, parent_id: 'invalid' })).status).toBe(400);
  expect((await post(route, 'Bearer valid', { ...data, quote: 'forged' })).status).toBe(400);
  expect(mutate).not.toHaveBeenCalled();
  expect((await post(route, 'Bearer valid', data)).status).toBe(200);
  expect(fixture.queryCalls).toContainEqual(['eq', 'kind', 'post']);
  expect(mutate).toHaveBeenCalledExactlyOnceWith({ type: 'comment', post_id, body: 'Ciao' }, false, fixture.identity);
  expect((await post(route, 'Bearer valid', { ...data, parent_id: personId })).status).toBe(200);
  expect(mutate).toHaveBeenLastCalledWith(
    { type: 'comment', post_id, body: 'Ciao', parent_id: personId }, false, fixture.identity,
  );
  vi.mocked(mutate).mockClear();
  fixture.story = null;
  expect((await post(route, 'Bearer valid', data)).status).toBe(404);
  expect(mutate).not.toHaveBeenCalled();
});


it('lists and updates native bookmarks only for the verified bearer', async () => {
  const route = 'native/saved';
  const post_id = fixture.story!.id;
  vi.mocked(savedPage).mockClear();
  vi.mocked(setBookmark).mockClear();
  expect((await get(route, '')).status).toBe(401);
  expect((await get(`${route}?post_id=${post_id}`, 'Bearer valid')).status).toBe(400);
  const page = await get(route, 'Bearer valid');
  expect(page.status).toBe(200);
  expect(page.headers.get('cache-control')).toContain('no-store');
  expect(savedPage).toHaveBeenCalledExactlyOnceWith(undefined, fixture.identity);
  expect((await post(route, undefined, { post_id, saved: true })).status).toBe(401);
  expect((await post(route, 'Bearer valid', { post_id, saved: true, user_id: post_id })).status).toBe(400);
  expect((await post(route, 'Bearer valid', { post_id, saved: true })).status).toBe(200);
  expect(setBookmark).toHaveBeenCalledExactlyOnceWith(fixture.identity, { post_id, saved: true });
  fixture.story = null;
  expect((await post(route, 'Bearer valid', { post_id, saved: true })).status).toBe(404);
  expect((await post(route, 'Bearer valid', { post_id, saved: false })).status).toBe(200);
  expect(setBookmark).toHaveBeenLastCalledWith(fixture.identity, { post_id, saved: false });
});


it('reads and writes only the signed-in member’s reaction to a visible post', async () => {
  const route = 'native/post/reaction';
  const post_id = fixture.story!.id;
  expect((await get(`${route}?id=${post_id}`, '')).status).toBe(401);
  const reaction = await get(`${route}?id=${post_id}`, 'Bearer valid');
  expect(reaction.headers.get('cache-control')).toContain('no-store');
  expect(await reaction.json()).toEqual({ emoji: '👍' });
  expect(fixture.queryCalls).toContainEqual(['eq', 'user_id', 'native-user']);
  expect(fixture.queryCalls).toContainEqual(['eq', 'target_type', 'post']);
  expect((await post(route, undefined, { post_id, emoji: null })).status).toBe(401);
  expect((await post(route, 'Bearer valid', { post_id, emoji: '👍', target_type: 'message' })).status).toBe(400);
  expect((await post(route, 'Bearer valid', { post_id, emoji: 'invalid' })).status).toBe(400);
  expect((await post(route, 'Bearer valid', { post_id, emoji: null })).status).toBe(200);
  expect(mutate).toHaveBeenCalledExactlyOnceWith(
    { type: 'react', target_type: 'post', target_id: post_id, emoji: null }, false, fixture.identity,
  );
  fixture.story = null;
  expect((await get(`${route}?id=${post_id}`, 'Bearer valid')).status).toBe(404);
});


it('accepts a poll vote only with bearer, MFA and the two vote IDs', async () => {
  const route = 'native/post/poll';
  const post_id = fixture.story!.id;
  const option_id = '00000000-0000-4000-8000-000000000022';
  expect((await get(`${route}?id=${post_id}`, '')).status).toBe(401);
  expect((await post(route, undefined, { post_id, option_id })).status).toBe(401);
  fixture.mfa = true;
  expect((await post(route, 'Bearer valid', { post_id, option_id })).status).toBe(403);
  fixture.mfa = false;
  expect((await post(route, 'Bearer valid', { post_id, option_id, user_id: post_id })).status).toBe(400);
  expect((await post(route, 'Bearer valid', { post_id, option_id: 'bad' })).status).toBe(400);
  expect(mutate).not.toHaveBeenCalled();
  expect((await post(route, 'Bearer valid', { post_id, option_id })).status).toBe(200);
  expect(mutate).toHaveBeenCalledExactlyOnceWith(
    { type: 'vote-poll', poll_id: post_id, option_id }, false, fixture.identity,
  );
});


it('searches ordinary visible native posts with a finite composite cursor', async () => {
  const route = 'native/search';
  const date = '2026-11-26T12:00:00.000Z';
  fixture.rows = Array.from({ length: 41 }, (_, index) => ({
    created_at: date,
    id: `00000000-0000-4000-8000-${String(41 - index).padStart(12, '0')}`,
  }));
  expect((await get(`${route}?q=mare`, '')).status).toBe(401);
  expect((await get(`${route}?q=${'x'.repeat(101)}`, 'Bearer valid')).status).toBe(400);
  const empty = await get(`${route}?q=%20`, 'Bearer valid');
  expect(await empty.json()).toEqual({ posts: [], nextCursor: null });
  expect(fixture.queryCalls).toEqual([]);
  const response = await get(`${route}?q=mare`, 'Bearer valid');
  expect(response.headers.get('cache-control')).toContain('no-store');
  const page = await response.json();
  expect(page.posts).toHaveLength(40);
  expect(page.nextCursor).toEqual({ created_at: date, post_id: fixture.rows[39].id });
  expect(fixture.queryCalls).toContainEqual(['eq', 'kind', 'post']);
  expect(fixture.queryCalls).toContainEqual(['textSearch', 'body', 'mare', { config: 'italian', type: 'websearch' }]);
  const cursor = new URLSearchParams({ q: 'mare', before: date, post_id: fixture.rows[39].id });
  await get(`${route}?${cursor}`, 'Bearer valid');
  expect(fixture.queryCalls).toContainEqual(['or',
    `created_at.lt.${date},and(created_at.eq.${date},id.lt.${fixture.rows[39].id})`,
  ]);
});


it('reads only a visible album and validates its contiguous page cursor', async () => {
  const postId = fixture.story!.id;
  const route = `native/post/album?id=${postId}`;
  expect((await get(route, '')).status).toBe(401);
  expect((await get(`${route}&item_id=${postId}`, 'Bearer valid')).status).toBe(400);
  const date = '2026-11-26T12:00:00.000Z';
  fixture.rows = Array.from({ length: 41 }, (_, index) => ({
    created_at: date,
    id: `00000000-0000-4000-8000-${String(41 - index).padStart(12, '0')}`,
  }));
  const response = await get(route, 'Bearer valid');
  expect(response.headers.get('cache-control')).toContain('no-store');
  const page = await response.json();
  expect(page.closed).toBe(false);
  expect(page.canClose).toBe(true);
  expect(page.canContribute).toBe(true);
  fixture.albumOwner = 'someone-else';
  expect((await (await get(route, 'Bearer valid')).json()).canClose).toBe(false);
  expect(page.items).toHaveLength(40);
  expect(page.nextCursor).toEqual({ created_at: date, item_id: fixture.rows[39].id });
  fixture.albumAvailable = false;
  expect((await get(route, 'Bearer valid')).status).toBe(404);
});


it('passes an explicit album close only to the authenticated owner-gated command', async () => {
  const route = 'native/post/album/close';
  const post_id = fixture.story!.id;
  expect((await post(route, undefined, { post_id })).status).toBe(401);
  fixture.mfa = true;
  expect((await post(route, 'Bearer valid', { post_id })).status).toBe(403);
  fixture.mfa = false;
  expect((await post(route, 'Bearer valid', { post_id, owner_id: post_id })).status).toBe(400);
  expect(mutate).not.toHaveBeenCalled();
  expect((await post(route, 'Bearer valid', { post_id })).status).toBe(200);
  expect(mutate).toHaveBeenCalledExactlyOnceWith({ type: 'close-album', post_id }, false, fixture.identity);
});


it('passes only explicit album contributions to the existing permission-gated commands', async () => {
  const post_id = fixture.story!.id;
  const add = { post_id, media_path: 'fixture/photo.jpg', caption: '  Foto  ' };
  expect((await post('native/post/album/add', undefined, add)).status).toBe(401);
  expect((await post('native/post/album/add', 'Bearer valid', { ...add, added_by: post_id })).status).toBe(400);
  expect((await post('native/post/album/add', 'Bearer valid', add)).status).toBe(200);
  expect(mutate).toHaveBeenLastCalledWith({
    type: 'add-album-item', ...add, caption: 'Foto',
  }, false, fixture.identity);
  expect((await post('native/post/album/remove', 'Bearer valid', { item_id: post_id })).status).toBe(200);
  expect(mutate).toHaveBeenLastCalledWith({
    type: 'remove-album-item', item_id: post_id,
  }, false, fixture.identity);
});


it('lists pending invitations for the bearer and responds through the guarded RPC', async () => {
  const post_id = fixture.story!.id;
  expect((await get('native/album-invitations', '')).status).toBe(401);
  fixture.rows = [Object.assign({ id: post_id, created_at: '2026-12-02T18:00:00Z' }, {
    post_id,
    inviter: { username: 'owner', display_name: 'Owner' },
    post: { content_warning: 'Avviso', body: 'Testo da non mostrare nell’invito' },
  })];
  const response = await get('native/album-invitations', 'Bearer valid');
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual({
    items: [{ post_id, inviter: { username: 'owner', display_name: 'Owner' }, preview: null }],
    nextCursor: null,
  });
  expect(fixture.queryCalls).toContainEqual(['eq', 'user_id', 'native-user']);
  expect(fixture.queryCalls).toContainEqual(['eq', 'status', 'invited']);
  expect((await post('native/album-invitations', 'Bearer valid', { post_id, accept: false, user_id: post_id })).status).toBe(400);
  expect((await post('native/album-invitations', 'Bearer valid', { post_id, accept: false })).status).toBe(200);
  expect(fixture.rpc).toHaveBeenCalledExactlyOnceWith('respond_to_album_invitation', {
    target_post: post_id, accept_invite: false,
  });
});

it('limits collaborator management to the narrow album commands', async () => {
  const post_id = fixture.story!.id;
  const route = 'native/post/album/collaborators';
  fixture.albumAvailable = false;
  expect((await get(`${route}?id=${post_id}`, 'Bearer valid')).status).toBe(404);
  const data = { post_id, user_id: post_id, type: 'set-collaborator-permission',
    can_media: false };
  expect((await post(route, undefined, data)).status).toBe(401);
  expect((await post(route, 'Bearer valid', { ...data, type: 'like' })).status).toBe(400);
  expect((await post(route, 'Bearer valid', data)).status).toBe(404);
  fixture.albumAvailable = true;
  expect((await post(route, 'Bearer valid', data)).status).toBe(200);
  expect(fixture.rpc).toHaveBeenCalledExactlyOnceWith('set_album_media_permission', {
    target_post: post_id, other: post_id, allow_media: false,
  });
});

it('writes only the caller avatar and returns a private JPEG or an empty response', async () => {
  const id = fixture.story!.id;
  const route = 'native/avatar';
  expect((await get(`${route}?id=${id}`, '')).status).toBe(401);
  expect((await get(`${route}?id=${id}`, 'Bearer valid')).status).toBe(204);
  const bytes = Uint8Array.from([0xff, 0xd8, 0xff, 0xff, 0xd9]);
  const write = (value: Uint8Array<ArrayBuffer>) => POST(new NextRequest(`https://sn.test/api/${route}`, {
    method: 'POST',
    headers: { authorization: 'Bearer valid', 'content-type': 'image/jpeg' },
    body: value,
  }), { params: Promise.resolve({ path: route.split('/') }) });
  expect((await write(Uint8Array.from([1, 2, 3]))).status).toBe(400);
  expect((await write(bytes)).status).toBe(200);
  expect(fixture.queryCalls).toContainEqual(['upsert', { profile_id: 'native-user', jpeg: '\\xffd8ffffd9' }]);
  fixture.avatar = { jpeg: '\\xffd8ffffd9' };
  const response = await get(`${route}?id=${id}`, 'Bearer valid');
  expect(response.headers.get('cache-control')).toContain('no-store');
  expect(response.headers.get('content-type')).toBe('image/jpeg');
  expect(new Uint8Array(await response.arrayBuffer())).toEqual(bytes);
});

it('limits native circles to the caller membership and requires an active membership for posts', async () => {
  const id = fixture.story!.id;
  expect((await get('native/circles', '')).status).toBe(401);
  expect((await get('native/circles', 'Bearer valid')).status).toBe(200);
  expect(fixture.queryCalls).toContainEqual(['eq', 'user_id', 'native-user']);
  fixture.circleActive = false;
  expect((await get(`native/circles/posts?id=${id}`, 'Bearer valid')).status).toBe(404);
  fixture.circleActive = true;
  expect((await get(`native/circles/posts?id=${id}`, 'Bearer valid')).status).toBe(200);
  expect(fixture.queryCalls).toContainEqual(['eq', 'status', 'active']);
  const payload = { circle_id: id, accept: true };
  expect((await post('native/circles', undefined, payload)).status).toBe(401);
  expect((await post('native/circles', 'Bearer valid', { ...payload, role: 'admin' })).status).toBe(400);
  expect((await post('native/circles', 'Bearer valid', payload)).status).toBe(200);
  expect(mutate).toHaveBeenCalledExactlyOnceWith({ type: 'respond-circle', ...payload }, false, fixture.identity);
});

it('limits native group lists and writes to the authenticated caller', async () => {
  const route = 'native/chat/groups';
  const id = fixture.story!.id;
  expect((await get(route, '')).status).toBe(401);
  expect((await get(`${route}?kind=groups`, 'Bearer valid')).status).toBe(200);
  expect(fixture.queryCalls).toContainEqual(['eq', 'user_id', 'native-user']);
  expect((await get(`${route}?kind=invites`, 'Bearer valid')).status).toBe(200);
  expect(fixture.queryCalls).toContainEqual(['eq', 'invitee_id', 'native-user']);
  expect((await post(route, undefined, { action: 'create', name: 'Gruppo' })).status).toBe(401);
  expect((await post(route, 'Bearer valid', { action: 'respond', groupId: id, accept: true, user_id: id })).status).toBe(400);
  expect((await post(route, 'Bearer valid', { action: 'create', name: '  Gruppo  ' })).status).toBe(200);
  expect(fixture.rpc).toHaveBeenLastCalledWith('create_chat_group', { group_name: 'Gruppo' });
  expect((await post(route, 'Bearer valid', { action: 'respond', groupId: id, accept: true })).status).toBe(200);
  expect(fixture.rpc).toHaveBeenLastCalledWith('respond_chat_group_invite', { target_group: id, accept_invite: true });
});

it('registers only the caller device and does not replace an existing public key', async () => {
  const { publicKey } = generateKeyPairSync('ec', { namedCurve: 'prime256v1' });
  const user_id = '00000000-0000-4000-8000-000000000075';
  const id = '00000000-0000-4000-8000-000000000076';
  const input = { id, user_id, label: 'Questo iPhone', public_key: publicKey.export({ format: 'jwk' }) };
  const route = 'native/chat/device';
  expect((await post(route, undefined, input)).status).toBe(401);
  expect((await post(route, 'Bearer valid', input)).status).toBe(403);
  fixture.identity.user.id = user_id;
  expect((await post(route, 'Bearer valid', { ...input, private_key: 'forged' })).status).toBe(400);
  expect((await post(route, 'Bearer valid', input)).status).toBe(200);
  expect((await post(route, 'Bearer valid', input)).status).toBe(200);
  expect(fixture.queryCalls.filter(([op]) => op === 'upsert')).toHaveLength(1);
  const other = generateKeyPairSync('ec', { namedCurve: 'prime256v1' }).publicKey.export({ format: 'jwk' });
  expect((await post(route, 'Bearer valid', { ...input, public_key: other })).status).toBe(409);
  expect(fixture.queryCalls.filter(([op]) => op === 'upsert')).toHaveLength(1);
});

it('limits native direct threads to mutual contacts and excludes plaintext and local-only packets', async () => {
  const other = fixture.story!.id;
  const route = `native/chat/thread?user=${other}`;
  expect((await get(route, '')).status).toBe(401);
  expect((await get(route, 'Bearer valid')).status).toBe(404);
  const local = { id: other, created_at: '2026-12-02T18:00:00Z' };
  fixture.rows = [
    Object.assign({ ...local }, { follower_id: 'native-user', following_id: other }),
    Object.assign({ ...local }, { follower_id: other, following_id: 'native-user',
      encrypted: { context: { retention: 'device' } } }),
  ];
  const response = await get(route, 'Bearer valid');
  expect(response.status).toBe(200);
  expect(response.headers.get('cache-control')).toContain('no-store');
  expect((await response.json()).messages).toEqual([]);
  expect((await post('native/chat/thread', 'Bearer valid', { user_id: other, body: 'plaintext' })).status).toBe(400);
  expect(mutate).not.toHaveBeenCalled();
});

it('accepts a bounded encrypted text packet with the authenticated context', async () => {
  const sender = '00000000-0000-4000-8000-000000000075';
  const other = '00000000-0000-4000-8000-000000000076';
  const id = '00000000-0000-4000-8000-000000000077';
  fixture.identity.user.id = sender;
  const row = { id, created_at: '2026-12-02T18:00:00Z' };
  fixture.rows = [
    { ...row, ...{ follower_id: sender, following_id: other } },
    { ...row, ...{ follower_id: other, following_id: sender } },
  ];
  const encrypted = {
    version: 1,
    context: { id, sender_id: sender, recipient_id: other, expires_at: null, retention: 'synced' },
    sender: { id: sender, user_id: sender, label: 'Fixture',
      public_key: { kty: 'EC', crv: 'P-256', x: 'a'.repeat(43), y: 'b'.repeat(43) } },
    salt: 'a'.repeat(44),
    iv: 'a'.repeat(16),
    ciphertext: 'aaaa',
    keys: { [sender]: { iv: 'aaaa', ciphertext: 'aaaa' }, [other]: { iv: 'aaaa', ciphertext: 'aaaa' } },
  };
  const payload = { id, user_id: other, encrypted, ttl: 0 };
  expect((await post('native/chat/thread', 'Bearer valid', {
    ...payload, encrypted: { ...encrypted, context: { ...encrypted.context, sender_id: other } },
  })).status).toBe(400);
  expect((await post('native/chat/thread', 'Bearer valid', payload)).status).toBe(200);
  expect(mutate).toHaveBeenCalledExactlyOnceWith({ type: 'message', ...payload }, false, fixture.identity);
  expect((await post('native/chat/thread', 'Bearer valid', { ...payload, media_path: `${other}/${id}` })).status).toBe(400);
  const photo = { ...payload, media_path: `${sender}/${id}` };
  expect((await post('native/chat/thread', 'Bearer valid', photo)).status).toBe(200);
  expect(mutate).toHaveBeenLastCalledWith({ type: 'message', ...photo }, false, fixture.identity);

});

it('limits native timer changes and message deletions to the intended direct thread', async () => {
  const other = fixture.story!.id;
  const id = '00000000-0000-4000-8000-000000000022';
  const settings = { user_id: other, temporary: true, duration: 3600 };
  const deletion = { user_id: other, message_id: id, everyone: false };
  expect((await post('native/chat/settings', undefined, settings)).status).toBe(401);
  expect((await post('native/chat/delete', undefined, deletion)).status).toBe(401);
  expect((await post('native/chat/settings', 'Bearer valid', settings)).status).toBe(404);
  const row = { id, created_at: '2026-12-02T18:00:00Z' };
  fixture.rows = [
    { ...row, ...{ follower_id: 'native-user', following_id: other } },
    { ...row, ...{ follower_id: other, following_id: 'native-user' } },
  ];
  expect((await post('native/chat/settings', 'Bearer valid', { ...settings, duration: 42 })).status).toBe(400);
  expect((await post('native/chat/settings', 'Bearer valid', settings)).status).toBe(200);
  expect(mutate).toHaveBeenLastCalledWith({ type: 'chat-settings', ...settings }, false, fixture.identity);
  fixture.asset = null;
  expect((await post('native/chat/delete', 'Bearer valid', deletion)).status).toBe(404);
  expect(fixture.queryCalls).toContainEqual(['eq', 'retention', 'synced']);
  fixture.asset = { path: id, mime: "application/octet-stream" };
  expect((await post('native/chat/delete', 'Bearer valid', deletion)).status).toBe(200);
  expect(mutate).toHaveBeenLastCalledWith({ type: 'delete-message', ...deletion }, false, fixture.identity);
});

it('acknowledges only current visible-thread revisions for the recipient', async () => {
  const other = fixture.story!.id;
  const id = '00000000-0000-4000-8000-000000000022';
  const date = '2026-12-02T18:00:00Z';
  fixture.rows = [
    { id, created_at: date, ...{ follower_id: 'native-user', following_id: other, revision: 3 } },
    { id: other, created_at: date, ...{ follower_id: other, following_id: 'native-user' } },
  ];
  const route = 'native/chat/receipts';
  expect((await post(route, undefined, { user_id: other, receipts: [{ id, revision: 3 }] })).status).toBe(401);
  expect((await post(route, 'Bearer valid', { user_id: other, receipts: [{ id, revision: 3, read: false }] })).status).toBe(400);
  const receipts = [{ id, revision: 2 }, { id, revision: 3 }, { id, revision: 3 }];
  expect((await post(route, 'Bearer valid', { user_id: other, receipts })).status).toBe(200);
  expect(fixture.queryCalls).toContainEqual(['eq', 'recipient_id', 'native-user']);
  expect(fixture.rpc).toHaveBeenCalledExactlyOnceWith('chat_receipt', {
    message_id: id, expected_revision: 3, was_read: true,
  });
});

it('returns receipt timestamps only for the current encrypted revision', async () => {
  const other = fixture.story!.id;
  const id = '00000000-0000-4000-8000-000000000022';
  const date = '2026-12-02T18:00:00Z';
  const row = {
    id, created_at: date, follower_id: 'native-user', following_id: other,
    encrypted: { context: { revision: 1, retention: 'synced' } },
    revision: 1, delivered_at: date, read_at: date,
  };
  fixture.rows = [row, { id: other, created_at: date, ...{ follower_id: other, following_id: 'native-user' } }];
  const route = `native/chat/thread?user=${other}`;
  const current = await (await get(route, 'Bearer valid')).json();
  expect(current.messages).toEqual([expect.objectContaining({ id, delivered_at: date, read_at: date })]);
  row.revision = 2;
  const stale = await (await get(route, 'Bearer valid')).json();
  expect(stale.messages).toEqual([]);
});

it('native notifications require bearer and MFA for listing and marking read', async () => {
  const path = 'native/notifications';
  for (const token of ['', 'Bearer invalid']) {
    expect((await get(path, token)).status).toBe(401);
    expect((await post(path, token, { id: personId })).status).toBe(401);
  }
  fixture.mfa = true;
  expect((await get(path, 'Bearer valid')).status).toBe(403);
  expect((await post(path, 'Bearer valid', { id: personId })).status).toBe(403);
  expect(fixture.queryCalls).toEqual([]);
});

it('native notifications paginate by timestamp and id within the caller account', async () => {
  const created_at = '2026-12-03T10:00:00+01:00';
  fixture.rows = Array.from({ length: 41 }, (_, index) => ({
    created_at, id: `00000000-0000-4000-8000-${String(41 - index).padStart(12, '0')}`,
  }));
  const response = await get('native/notifications', 'Bearer valid');
  expect(response.status).toBe(200);
  expect(response.headers.get('cache-control')).toContain('no-store');
  const page = await response.json();
  expect(page.items).toEqual(fixture.rows.slice(0, 40));
  expect(page.nextCursor).toEqual(fixture.rows[39]);
  expect(fixture.queryCalls).toEqual([
    ['eq', 'user_id', 'native-user'],
    ['eq', 'post.kind', 'post'],
    ['order', 'created_at', { ascending: false }],
    ['order', 'id', { ascending: false }],
    ['limit', 41],
  ]);
  const query = new URLSearchParams({ before: created_at, id: page.nextCursor.id });
  fixture.rows = fixture.rows.slice(40);
  const next = await get(`native/notifications?${query}`, 'Bearer valid');
  expect(await next.json()).toEqual({ items: fixture.rows, nextCursor: null });
  expect(fixture.queryCalls).toContainEqual([
    'or', `created_at.lt.${created_at},and(created_at.eq.${created_at},id.lt.${page.nextCursor.id})`,
  ]);
  expect((await get('native/notifications?before=invalid', 'Bearer valid')).status).toBe(400);
});

it('native notification writes accept only the id and mark the caller row as read', async () => {
  const path = 'native/notifications';
  expect((await post(path, 'Bearer valid', { id: personId, user_id: 'other' })).status).toBe(400);
  expect((await post(path, 'Bearer valid', { id: 'invalid' })).status).toBe(400);
  expect(fixture.queryCalls).toEqual([]);
  const response = await post(path, 'Bearer valid', { id: personId });
  expect(await response.json()).toEqual({ ok: true });
  expect(fixture.queryTable).toBe('notifications');
  expect(fixture.queryCalls).toEqual([
    ['update', { read: true }],
    ['eq', 'user_id', 'native-user'],
    ['eq', 'id', personId],
  ]);
});

it('native mention preferences default to enabled and reuse the private web operation', async () => {
  const path = 'native/mention-preference';
  expect((await get(path, '')).status).toBe(401);
  expect((await post(path, undefined, { enabled: false })).status).toBe(401);
  fixture.mfa = true;
  expect((await get(path, 'Bearer valid')).status).toBe(403);
  expect((await post(path, 'Bearer valid', { enabled: false })).status).toBe(403);
  fixture.mfa = false;
  const response = await get(path, 'Bearer valid');
  expect(await response.json()).toEqual({ enabled: true });
  expect(response.headers.get('cache-control')).toContain('no-store');
  expect(fixture.queryTable).toBe('mention_preferences');
  expect(fixture.queryCalls).toEqual([['eq', 'user_id', 'native-user']]);
  expect((await post(path, 'Bearer valid', { enabled: false, user_id: 'other' })).status).toBe(400);
  expect(mutate).not.toHaveBeenCalled();
  expect((await post(path, 'Bearer valid', { enabled: false })).status).toBe(200);
  expect(mutate).toHaveBeenCalledWith(
    { type: 'mention-preference', enabled: false }, false, fixture.identity,
  );
});

it('native post detail is bearer-only and checks current visibility and expiry', async () => {
  const path = `native/post/detail?id=${personId}`;
  expect((await get(path, '')).status).toBe(401);
  fixture.mfa = true;
  expect((await get(path, 'Bearer valid')).status).toBe(403);
  fixture.mfa = false;
  expect((await get('native/post/detail?id=invalid', 'Bearer valid')).status).toBe(400);
  const response = await get(path, 'Bearer valid');
  expect(response.status).toBe(200);
  expect(await response.json()).toEqual(fixture.story);
  expect(fixture.queryCalls).toContainEqual(['eq', 'id', personId]);
  expect(fixture.queryCalls).toContainEqual(['eq', 'kind', 'post']);
  expect(fixture.queryCalls).toContainEqual(['or', expect.stringMatching(/^expires_at\.is\.null,expires_at\.gt\./)]);
  fixture.story = null;
  expect((await get(path, 'Bearer valid')).status).toBe(404);
});

it('lists caller blocks only, with bounded UUID pagination', async () => {
  const path = 'native/blocks';
  expect((await get(path, '')).status).toBe(401);
  fixture.mfa = true;
  expect((await get(path, 'Bearer valid')).status).toBe(403);
  fixture.mfa = false;
  expect((await get(`${path}?after=invalid`, 'Bearer valid')).status).toBe(400);
  const rows = Array.from({ length: 41 }, (_, index) => ({
    blocked_id: `00000000-0000-4000-8000-${String(index + 1).padStart(12, '0')}`,
  }));
  fixture.rowsByTable.blocks = rows;
  const response = await get(`${path}?after=${personId}`, 'Bearer valid');
  expect(response.headers.get('cache-control')).toContain('no-store');
  expect(await response.json()).toEqual({
    items: rows.slice(0, 40).map(({ blocked_id }) => blocked_id),
    nextCursor: rows[39].blocked_id,
  });
  expect(fixture.queryCalls).toContainEqual(['eq', 'blocker_id', 'native-user']);
  expect(fixture.queryCalls).toContainEqual(['gt', 'blocked_id', personId]);
});

it('opens notification event and group destinations only while visible', async () => {
  for (const [route, fixtureKey, result] of [
    ['native/event', 'eventAvailable', { title: 'Evento sintetico' }],
    ['native/chat/group', 'groupAvailable', { name: 'Gruppo sintetico' }],
  ] as const) {
    const path = `${route}?id=${personId}`;
    expect((await get(path, '')).status).toBe(401);
    fixture.mfa = true;
    expect((await get(path, 'Bearer valid')).status).toBe(403);
    fixture.mfa = false;
    expect((await get(`${route}?id=invalid`, 'Bearer valid')).status).toBe(400);
    expect(await (await get(path, 'Bearer valid')).json()).toEqual(result);
    fixture[fixtureKey] = false;
    expect((await get(path, 'Bearer valid')).status).toBe(404);
  }
  expect(fixture.queryCalls).toContainEqual(['eq', 'user_id', 'native-user']);
});

it('shares ordinary posts and visible comments using the existing user mutation', async () => {
  const path = 'native/shares';
  const postId = fixture.story!.id;
  const input = {
    target_type: 'post', target_id: postId, destination_type: 'circle',
    destination_id: personId, note: ' Da leggere ',
  };
  expect((await post(path, undefined, input)).status).toBe(401);
  fixture.mfa = true;
  expect((await post(path, 'Bearer valid', input)).status).toBe(403);
  fixture.mfa = false;
  expect((await post(path, 'Bearer valid', { ...input, user_id: personId })).status).toBe(400);
  expect((await post(path, 'Bearer valid', { ...input, target_type: 'comment' })).status).toBe(404);
  expect(mutate).not.toHaveBeenCalled();
  expect((await post(path, 'Bearer valid', input)).status).toBe(200);
  expect(mutate).toHaveBeenLastCalledWith({ type: 'share', ...input, note: 'Da leggere' }, false, fixture.identity);
  const comment = { ...input, target_type: 'comment', target_id: personId, note: '' };
  fixture.rowsByTable.comments = [{ id: personId, post_id: postId }];
  expect((await post(path, 'Bearer valid', comment)).status).toBe(200);
  expect(mutate).toHaveBeenLastCalledWith({ type: 'share', ...comment }, false, fixture.identity);
});

it('reads shares for the chosen circle or reciprocal chat and drops inaccessible targets', async () => {
  const id = personId;
  const postId = fixture.story!.id;
  const created_at = '2026-12-03T11:00:00Z';
  fixture.rowsByTable.shares = [
    { id, user_id: 'native-user', target_type: 'comment', target_id: id, note: 'Nota', created_at },
    { id: postId, user_id: 'native-user', target_type: 'post', target_id: id, note: 'Nascosta', created_at },
  ];
  fixture.rowsByTable.comments = [{ id, post_id: postId }];
  fixture.rowsByTable.posts = [{ id: postId }];
  const relativePath = `native/shares?destination=circle&id=${id}`;
  expect((await get(relativePath, '')).status).toBe(401);
  expect((await get(`${relativePath}&share_id=${postId}`, 'Bearer valid')).status).toBe(400);
  fixture.circleActive = false;
  expect((await get(relativePath, 'Bearer valid')).status).toBe(404);
  fixture.circleActive = true;
  const expected = {
    items: [{ id, user_id: 'native-user', target_type: 'comment', post_id: postId, comment_id: id, note: 'Nota', created_at }],
    nextCursor: null,
  };
  expect(await (await get(relativePath, 'Bearer valid')).json()).toEqual(expected);
  expect(fixture.queryCalls).toContainEqual(['eq', 'destination_id', id]);
  const chat = `native/shares?destination=chat&id=${id}`;
  expect((await get(chat, 'Bearer valid')).status).toBe(404);
  fixture.rowsByTable.follows = [
    { follower_id: 'native-user', following_id: id },
    { follower_id: id, following_id: 'native-user' },
  ];
  expect(await (await get(chat, 'Bearer valid')).json()).toEqual(expected);
  expect(fixture.queryCalls).toContainEqual([
    'or', `and(user_id.eq.native-user,destination_id.eq.${id}),and(user_id.eq.${id},destination_id.eq.native-user)`,
  ]);
});

it('pages reciprocal contacts under the caller profile policies', async () => {
  const path = 'native/contacts';
  expect((await get(path, '')).status).toBe(401);
  fixture.mfa = true;
  expect((await get(path, 'Bearer valid')).status).toBe(403);
  fixture.mfa = false;
  expect((await get(`${path}?after=invalid`, 'Bearer valid')).status).toBe(400);
  const items = [{ id: personId, username: 'test', display_name: 'Contatto', bio: '' }];
  fixture.rowsByTable.profiles = items.map((item) => ({ ...item, outgoing: [], incoming: [] }));
  const response = await get(`${path}?after=${personId}`, 'Bearer valid');
  expect(await response.json()).toEqual({ items, nextCursor: null });
  expect(fixture.queryCalls).toContainEqual(['eq', 'outgoing.following_id', 'native-user']);
  expect(fixture.queryCalls).toContainEqual(['eq', 'incoming.follower_id', 'native-user']);
  expect(fixture.queryCalls).toContainEqual(['eq', 'incoming.accepted', true]);
  expect(fixture.queryCalls).toContainEqual(['eq', 'outgoing.accepted', true]);
  expect(fixture.queryCalls).toContainEqual(['gt', 'id', personId]);
});
