import { expect, it, vi } from 'vitest';
import { nativePoll } from '@/lib/server/native-polls';

const id = '00000000-0000-4000-8000-000000000001';
const option = '00000000-0000-4000-8000-000000000002';

function subject(closesAt: string | null, selected: boolean, visible = true) {
  const rpc = vi.fn(async () => ({
    data: visible ? [{ option_id: option, votes: 7, selected }] : [],
    error: null,
  }));
  const db = {
    from: () => ({
      select: () => ({
        eq: () => ({ maybeSingle: async () => ({ data: { closes_at: closesAt }, error: null }) }),
      }),
    }),
    rpc,
  };
  return { identity: { db } as unknown as Parameters<typeof nativePoll>[0], rpc };
}

it('keeps ongoing poll totals out of the response before the caller votes', async () => {
  const { identity, rpc } = subject(null, false);
  await expect(nativePoll(identity, id)).resolves.toEqual({
    closed: false,
    selected: null,
    results: [],
  });
  expect(rpc).toHaveBeenCalledExactlyOnceWith('poll_results', { target_polls: [id] });
});

it('returns only option counts after voting or after close', async () => {
  const results = [{ option_id: option, votes: 7 }];
  await expect(nativePoll(subject(null, true).identity, id)).resolves.toEqual({
    closed: false,
    selected: option,
    results,
  });
  await expect(nativePoll(subject('2000-01-01T00:00:00Z', false).identity, id)).resolves.toEqual({
    closed: true,
    selected: null,
    results,
  });
});

it('treats a poll revoked before results are read as unavailable', async () => {
  await expect(nativePoll(subject(null, false, false).identity, id)).rejects.toMatchObject({
    status: 404,
  });
});
