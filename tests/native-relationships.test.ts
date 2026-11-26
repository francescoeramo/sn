import { beforeEach, expect, it } from 'vitest';
import { changeNativeRelationship, nativeFollowRequests, nativeRelationship, relationshipInput } from '@/lib/server/native-relationships';

const me = '00000000-0000-4000-8000-000000000001';
const target = '00000000-0000-4000-8000-000000000002';
let visible = true;
let blocked = false;
let follows: { follower_id: string; following_id: string; accepted: boolean }[] = [];
let requests: { follower_id: string }[] = [];
const calls: unknown[][] = [];
function from(table: string) {
  calls.push(['from', table]);
  let writing = false;
  const query = {
    select: (columns: string) => { calls.push(['select', table, columns]); return query; },
    eq: (key: string, value: unknown) => { calls.push(['eq', table, key, value]); return query; },
    or: (value: string) => { calls.push(['or', table, value]); return query; },
    lt: (key: string, value: string) => { calls.push(['lt', table, key, value]); return query; },
    order: (key: string, value: object) => { calls.push(['order', table, key, value]); return query; },
    limit: (value: number) => { calls.push(['limit', table, value]); return query; },
    upsert: (value: object, options: object) => { writing = true; calls.push(['upsert', table, value, options]); return query; },
    update: (value: object) => { writing = true; calls.push(['update', table, value]); return query; },
    delete: () => { writing = true; calls.push(['delete', table]); return query; },
    maybeSingle: async () => ({ data: visible ? { id: target } : null, error: null }),
    then: (resolve: (value: object) => unknown) => Promise.resolve({ data: writing ? [] : table === 'blocks' ? (blocked ? [{ blocked_id: target }] : []) : requests.length ? requests : follows, error: null }).then(resolve),
  };
  return query;
}
const subject = { db: { from }, user: { id: me } } as unknown as Parameters<typeof nativeRelationship>[0];
beforeEach(() => { visible = true; blocked = false; follows = []; requests = []; calls.length = 0; });
it('returns only caller relationship directions and a recoverable own-block state', async () => {
  follows = [{ follower_id: me, following_id: target, accepted: false }, { follower_id: target, following_id: me, accepted: true }];
  expect(await nativeRelationship(subject, target)).toMatchObject({ outgoing: 'pending', incoming: 'accepted', blocked: false });
  expect(calls).toContainEqual(['eq', 'blocks', 'blocker_id', me]);
  visible = false; blocked = true; calls.length = 0;
  expect(await nativeRelationship(subject, target)).toEqual({ target_id: target, is_self: false, blocked: true, outgoing: 'none', incoming: 'none' });
  expect(calls).not.toContainEqual(['from', 'profiles']);
});
it('rejects unavailable targets without revealing who blocked whom', async () => {
  visible = false;
  await expect(nativeRelationship(subject, target)).rejects.toMatchObject({ status: 404 });
  await expect(changeNativeRelationship(subject, { target_id: target, action: 'follow' })).rejects.toMatchObject({ status: 404 });
  expect(calls.some(c => c[0] === 'upsert')).toBe(false);
});
it.each(['follow', 'unfollow', 'accept', 'reject', 'block', 'unblock'] as const)('scopes explicit %s operation to the caller', async action => {
  expect(await changeNativeRelationship(subject, { target_id: target, action })).toEqual({ ok: true });
  if (action === 'follow') expect(calls).toContainEqual(['upsert', 'follows', { follower_id: me, following_id: target }, { onConflict: 'follower_id,following_id', ignoreDuplicates: true }]);
  if (action === 'unfollow') {
    expect(calls).toContainEqual(['eq', 'follows', 'follower_id', me]);
    expect(calls).toContainEqual(['eq', 'follows', 'following_id', target]);
  }
  if (action === 'accept' || action === 'reject') {
    expect(calls).toContainEqual(['eq', 'follows', 'follower_id', target]);
    expect(calls).toContainEqual(['eq', 'follows', 'following_id', me]);
    expect(calls).toContainEqual(['eq', 'follows', 'accepted', false]);
  }
  if (action === 'block') expect(calls).toContainEqual(['upsert', 'blocks', { blocker_id: me, blocked_id: target }, { onConflict: 'blocker_id,blocked_id', ignoreDuplicates: true }]);
  if (action === 'unblock') expect(calls).toContainEqual(['eq', 'blocks', 'blocker_id', me]);
});
it('does not toggle or reinsert an existing block and forbids self actions', async () => {
  blocked = true; visible = false;
  await changeNativeRelationship(subject, { target_id: target, action: 'block' });
  expect(calls.some(c => c[0] === 'upsert')).toBe(false);
  await expect(changeNativeRelationship(subject, { target_id: me, action: 'unfollow' })).rejects.toMatchObject({ status: 400 });
});
it('validates a strict action allowlist with caller identity excluded from payload', () => {
  expect(relationshipInput.safeParse({ target_id: target, action: 'follow', follower_id: target }).success).toBe(false);
  expect(relationshipInput.safeParse({ target_id: target, action: 'delete-account' }).success).toBe(false);
});
it('lists only incoming pending requests with deliberate UUID pagination', async () => {
  requests = Array.from({ length: 41 }, (_, i) => ({ follower_id: `00000000-0000-4000-8000-${String(100-i).padStart(12,'0')}` }));
  const page = await nativeFollowRequests(subject, target);
  expect(page.requests).toHaveLength(40);
  expect(page.nextCursor).toBe(requests[39].follower_id);
  expect(calls).toContainEqual(['eq', 'follows', 'following_id', me]);
  expect(calls).toContainEqual(['eq', 'follows', 'accepted', false]);
  expect(calls).toContainEqual(['lt', 'follows', 'follower_id', target]);
});
