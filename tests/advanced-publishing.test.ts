import { beforeEach, expect, it, vi } from 'vitest';
const fixture = vi.hoisted(() => ({ calls: [] as [string, unknown][], fail: '' }));
vi.mock('@/lib/server/federation', () => ({
  publicPostBy: async () => null,
  enqueueFederatedActivity: vi.fn(),
  ensureFederationActorKey: vi.fn(),
}));
import { mutate } from '@/lib/server/social';
import type { identity } from '@/lib/server/supabase';
const query = {
  insert(value: unknown) {
    fixture.calls.push(['insert', value]);
    return this;
  },
  select() {
    return this;
  },
  single: async () => ({ data: { id: 'post-id', activity_key: 'key' }, error: null }),
  then(resolve: (v: unknown) => unknown) {
    return Promise.resolve({
      data: null,
      error: fixture.fail === 'media' ? { message: 'Rejected', code: '42501' } : null,
    }).then(resolve);
  },
};
const caller = {
  user: { id: 'owner' },
  profile: { id: 'owner' },
  db: {
    from: () => query,
    rpc: async (name: string, args: unknown) => {
      fixture.calls.push([name, args]);
      return {
        data: null,
        error: fixture.fail === name ? { message: 'Rejected', code: '42501' } : null,
      };
    },
  },
} as unknown as Awaited<ReturnType<typeof identity>>;
beforeEach(() => {
  fixture.calls = [];
  fixture.fail = '';
});
it('creates the post, ordered media, collaboration and invitations once', async () => {
  const media = [
    { media_path: 'owner/a', alt: 'Prima', caption: 'Uno' },
    { media_path: 'owner/b', alt: 'Seconda', caption: 'Due' },
  ];
  const other = '00000000-0000-4000-8000-000000000020';
  await mutate(
    {
      type: 'post',
      kind: 'post',
      body: '',
      alt: '',
      media_path: null,
      media,
      collaborators: [other],
    },
    false,
    caller,
  );
  expect(fixture.calls.map(([name]) => name)).toEqual([
    'insert',
    'insert',
    'open_collaboration',
    'invite_collaborator',
  ]);
  expect(fixture.calls[1][1]).toEqual(
    media.map((item, position) => ({
      ...item,
      media_type: null,
      position,
      owner_id: 'owner',
      post_id: 'post-id',
    })),
  );
  expect(fixture.calls[3][1]).toEqual({ target_post: 'post-id', other });
});
it('marks a failed invitation after creation as possibly committed and never retries', async () => {
  fixture.fail = 'invite_collaborator';
  await expect(
    mutate(
      {
        type: 'post',
        kind: 'post',
        body: 'Album',
        alt: '',
        media_path: null,
        collaborators: ['00000000-0000-4000-8000-000000000020'],
      },
      false,
      caller,
    ),
  ).rejects.toMatchObject({ status: 500 });
  expect(fixture.calls.map(([name]) => name)).toEqual([
    'insert',
    'open_collaboration',
    'invite_collaborator',
  ]);
});
it('publishes a poll through the existing atomic RPC without creating an ordinary post', async () => {
  await mutate(
    {
      type: 'post',
      kind: 'post',
      body: 'Domanda?',
      alt: '',
      media_path: null,
      poll: { options: ['Uno', 'Due'], duration: null },
    },
    false,
    caller,
  );
  expect(fixture.calls).toEqual([
    [
      'create_poll',
      { question: 'Domanda?', warning: '', options: ['Uno', 'Due'], duration_seconds: null },
    ],
  ]);
});

it('keeps media failure after post insertion ambiguous without repeating the insert', async () => {
  fixture.fail = 'media';
  await expect(
    mutate(
      {
        type: 'post',
        kind: 'post',
        body: 'Foto',
        alt: '',
        media_path: null,
        media: [{ media_path: 'owner/a', alt: '', caption: '' }],
      },
      false,
      caller,
    ),
  ).rejects.toMatchObject({ status: 500 });
  expect(fixture.calls.map(([name]) => name)).toEqual(['insert', 'insert']);
});
