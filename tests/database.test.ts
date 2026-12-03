import { PGlite } from '@electric-sql/pglite';
import { beforeAll, afterAll, describe, it, expect } from 'vitest';
import {
  newDevice,
  seal,
  sealGroup,
  type GroupChatContext,
  type LocalDevice,
} from '../lib/crypto/chat';
import { readFileSync, readdirSync } from 'node:fs';

let db: PGlite;
const alice = '00000000-0000-4000-8000-000000000001';
const bob = '00000000-0000-4000-8000-000000000002';
const eve = '00000000-0000-4000-8000-000000000003';
const devices: Record<string, LocalDevice> = {};
async function send(
  from: string,
  to: string,
  ttl = 86400,
  path: string | null = null,
  retention: 'synced' | 'device' = 'synced',
) {
  if ([0, 3600, 10800, 86400, 172800, 604800, 2592000].includes(ttl))
    await asUser(from, 'select public.set_chat_settings($1,$2,$3)', [to, ttl !== 0, ttl || 86400]);
  const context = {
    id: crypto.randomUUID(),
    sender_id: from,
    recipient_id: to,
    expires_at: ttl ? new Date(Date.now() + Math.max(ttl, 3600) * 1000).toISOString() : null,
    retention,
  };
  const { sealed } = await seal(devices[from], [devices[from], devices[to]], context, 'Messaggio');
  await asUser(
    from,
    "insert into public.messages(id,sender_id,recipient_id,body,ttl_seconds,media_path,encrypted) values($1,$2,$3,'',$4,$5,$6)",
    [context.id, from, to, ttl, path, sealed],
  );
  return context.id;
}
async function asUser<T>(id: string, query: string, params: unknown[] = []) {
  await db.exec(
    `set role authenticated; select set_config('request.jwt.claim.sub','${id}',false);`,
  );
  try {
    return (await db.query<T>(query, params)).rows;
  } finally {
    await db.exec('reset role;');
  }
}
async function invite(email: string, token: string) {
  await db.query(
    "insert into private.invites(token_hash,email) values(encode(sha256(convert_to($1,'UTF8')),'hex'),$2)",
    [token, email],
  );
}
async function signup(id: string, email: string, username: string, token: string) {
  return db.query('insert into auth.users(id,email,raw_user_meta_data) values($1,$2,$3)', [
    id,
    email,
    { username, invite_code: token },
  ]);
}
beforeAll(async () => {
  db = new PGlite();
  await db.exec(`create role anon; create role authenticated; create role service_role bypassrls;
    create schema auth; create table auth.users(id uuid primary key,email text,raw_user_meta_data jsonb);
    create table auth.mfa_factors(id uuid primary key default gen_random_uuid(),user_id uuid references auth.users,status text);
    create table auth.sessions(id uuid primary key,user_id uuid references auth.users,created_at timestamptz default now(),updated_at timestamptz default now());
    create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
    create function auth.jwt() returns jsonb language sql stable as $$ select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb $$;
    grant usage on schema auth to authenticated,anon,service_role;grant execute on function auth.uid() to authenticated,anon,service_role;grant execute on function auth.jwt() to authenticated,anon,service_role;
    create schema storage;create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
    create table storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text,name text unique,metadata jsonb,owner_id text);
    alter table storage.objects enable row level security;grant usage on schema storage to authenticated;grant select,insert,delete,update on storage.objects to authenticated;`);
  for (const file of readdirSync('supabase/migrations')
    .filter((f) => f.endsWith('.sql'))
    .sort())
    await db.exec(readFileSync('supabase/migrations/' + file, 'utf8'));
  for (const [id, email, name] of [
    [alice, 'a@example.test', 'alice'],
    [bob, 'b@example.test', 'bob'],
    [eve, 'e@example.test', 'eve'],
  ]) {
    await invite(email, name.repeat(12));
    await signup(id, email, name, name.repeat(12));
    const device = await newDevice(id);
    devices[id] = device;
    await asUser(
      id,
      'insert into public.chat_devices(id,user_id,public_key,label) values($1,$2,$3,$4)',
      [device.id, id, device.public_key, device.label],
    );
  }
  // Author-bound insert, then retrieve its generated ID via SQL owner for the tests.
  await asUser(alice, "insert into public.posts(author_id,body) values($1,'Solo follower')", [
    alice,
  ]);
}, 30000);
afterAll(async () => {
  await db.close();
});
describe('Autorizzazioni Postgres reali (PGlite)', () => {
  it('mostra solo le proprie sessioni e protegge quella corrente', async () => {
    const current = '10000000-0000-4000-8000-000000000001';
    const other = '10000000-0000-4000-8000-000000000002';
    const foreign = '10000000-0000-4000-8000-000000000003';
    await db.query('insert into auth.sessions(id,user_id) values($1,$2),($3,$2),($4,$5)', [
      current,
      alice,
      other,
      foreign,
      bob,
    ]);
    await db.exec(
      `set role authenticated;select set_config('request.jwt.claim.sub','${alice}',false);select set_config('request.jwt.claims','{"session_id":"${current}"}',false);`,
    );
    try {
      const listed = await db.query<{ id: string; is_current: boolean }>(
        'select id,is_current from public.my_sessions()',
      );
      expect(listed.rows).toEqual([
        { id: current, is_current: true },
        { id: other, is_current: false },
      ]);
      await expect(db.query('select public.revoke_my_session($1)', [current])).rejects.toThrow(
        'sessione corrente',
      );
      await db.query('select public.revoke_my_session($1)', [other]);
    } finally {
      await db.exec('reset role;');
    }
    const remaining = await db.query<{ id: string }>('select id from auth.sessions order by id');
    expect(remaining.rows.map((row) => row.id)).toEqual([current, foreign]);
  });
  it('crea sondaggi atomici, accetta un solo voto e non espone chi ha votato', async () => {
    const created = await asUser<{ create_poll: string }>(
      alice,
      "select public.create_poll('Dove andiamo?','',array['Mare','Montagna'],86400)",
    );
    const pollId = created[0].create_poll;
    const options = await asUser<{ id: string; body: string }>(
      alice,
      'select id,body from public.poll_options where poll_id=$1 order by position',
      [pollId],
    );
    expect(options.map((option) => option.body)).toEqual(['Mare', 'Montagna']);
    await asUser(alice, 'select public.vote_poll($1,$2)', [pollId, options[0].id]);
    await expect(
      asUser(alice, 'select public.vote_poll($1,$2)', [pollId, options[1].id]),
    ).rejects.toThrow('già votato');
    const results = await asUser<{ votes: bigint; selected: boolean }>(
      alice,
      'select votes,selected from public.poll_results(array[$1]::uuid[]) where option_id=$2',
      [pollId, options[0].id],
    );
    expect(Number(results[0].votes)).toBe(1);
    expect(results[0].selected).toBe(true);
    await expect(asUser(alice, 'select * from public.poll_votes')).rejects.toThrow(
      /permission denied/,
    );
    await db.query('delete from public.posts where id=$1', [pollId]);
  });
  it('attiva RLS su ogni tabella applicativa e privata', async () => {
    const r = await db.query<{ relname: string }>(
      "select relname from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname in ('public','private') and c.relkind='r' and not c.relrowsecurity",
    );
    expect(r.rows).toEqual([]);
  });
  it('consente di completare solo il proprio onboarding', async () => {
    await asUser(alice, 'update public.profiles set onboarded_at=now() where id=$1', [alice]);
    await asUser(bob, 'update public.profiles set onboarded_at=now() where id=$1', [alice]);
    const profiles = await db.query<{ id: string; onboarded_at: string | null }>(
      'select id,onboarded_at from public.profiles where id in($1,$2) order by id',
      [alice, bob],
    );
    expect(profiles.rows[0].onboarded_at).not.toBeNull();
    expect(profiles.rows[1].onboarded_at).toBeNull();
  });
  it('limita atomicamente i tentativi Auth senza esporre il contatore', async () => {
    const rateKey = 'a'.repeat(64);
    await db.exec('set role service_role;');
    try {
      const attempts = await db.query<{ allowed: boolean }>(
        "select public.consume_auth_rate($1,'login',2,900) as allowed from generate_series(1,3)",
        [rateKey],
      );
      expect(attempts.rows.map((row) => row.allowed)).toEqual([true, true, false]);
    } finally {
      await db.exec('reset role;');
    }
    await expect(
      asUser(alice, "select public.consume_auth_rate($1,'login',2,900)", [rateKey]),
    ).rejects.toThrow(/permission denied/);
  });
  it('nega registrazioni senza invito', async () => {
    await expect(
      signup('00000000-0000-4000-8000-000000000009', 'no@example.test', 'outsider', 'bad'),
    ).rejects.toThrow('Invito non valido');
  });
  it('un invito è legato all’email e si usa una sola volta', async () => {
    await expect(
      signup(
        '00000000-0000-4000-8000-000000000009',
        'a@example.test',
        'outsider',
        'alice'.repeat(12),
      ),
    ).rejects.toThrow('Invito non valido');
  });
  it('rimuove il token invito dai metadati utente', async () => {
    const r = await db.query<{ raw_user_meta_data: Record<string, string> }>(
      'select raw_user_meta_data from auth.users where id=$1',
      [alice],
    );
    expect(r.rows[0].raw_user_meta_data.invite_code).toBeUndefined();
  });
  it('nega lettura anonima e di profili inesistenti', async () => {
    await db.exec('set role anon');
    try {
      await expect(db.query('select * from public.posts')).rejects.toThrow('permission denied');
    } finally {
      await db.exec('reset role');
    }
    expect(
      await asUser('00000000-0000-4000-8000-000000000099', 'select * from public.posts'),
    ).toHaveLength(0);
  });
  it('protegge la foto profilo con visibilità e proprietà del profilo', async () => {
    await asUser(alice,
      "insert into public.profile_avatars(profile_id,jpeg) values($1,decode('ffd8ffffd9','hex'))",
      [alice],
    );
    expect(await asUser(bob, 'select profile_id from public.profile_avatars where profile_id=$1', [alice]))
      .toEqual([{ profile_id: alice }]);
    expect(await asUser(bob, 'delete from public.profile_avatars where profile_id=$1 returning profile_id', [alice]))
      .toEqual([]);
    await expect(asUser(bob,
      "insert into public.profile_avatars(profile_id,jpeg) values($1,decode('ffd8ffffd9','hex'))",
      [eve],
    )).rejects.toThrow('row-level security');
    await expect(asUser(alice,
      "update public.profile_avatars set jpeg=decode('0000000000','hex') where profile_id=$1", [alice],
    )).rejects.toThrow('check constraint');
    await asUser(alice, 'insert into public.blocks(blocker_id,blocked_id) values($1,$2)', [alice, bob]);
    expect(await asUser(bob, 'select profile_id from public.profile_avatars where profile_id=$1', [alice]))
      .toEqual([]);
    await asUser(alice, 'delete from public.blocks where blocker_id=$1 and blocked_id=$2', [alice, bob]);
    await asUser(alice, 'delete from public.profile_avatars where profile_id=$1', [alice]);
  });

  it('non mostra post privati a estranei', async () =>
    expect(await asUser(bob, 'select * from public.posts')).toHaveLength(0));
  it('una richiesta di follow resta in attesa', async () => {
    await asUser(bob, 'insert into public.follows(follower_id,following_id) values($1,$2)', [
      bob,
      alice,
    ]);
    expect(
      (await asUser<{ accepted: boolean }>(bob, 'select accepted from public.follows'))[0].accepted,
    ).toBe(false);
    expect(await asUser(bob, 'select * from public.posts')).toHaveLength(0);
  });
  it('non permette di approvare da soli la propria richiesta', async () => {
    await asUser(bob, 'update public.follows set accepted=true where follower_id=$1', [bob]);
    expect(
      (await asUser<{ accepted: boolean }>(bob, 'select accepted from public.follows'))[0].accepted,
    ).toBe(false);
  });
  it('solo il destinatario può approvare e rendere visibili i post', async () => {
    await asUser(alice, 'update public.follows set accepted=true where follower_id=$1', [bob]);
    expect(await asUser(bob, 'select * from public.posts')).toHaveLength(1);
  });
  it('non duplica la notifica se la stessa richiesta di follow viene inviata di nuovo', async () => {
    await asUser(bob, 'delete from public.follows where follower_id=$1 and following_id=$2', [
      bob,
      alice,
    ]);
    await asUser(bob, 'insert into public.follows(follower_id,following_id) values($1,$2)', [
      bob,
      alice,
    ]);
    expect(
      await asUser(
        alice,
        "select id from public.notifications where actor_id=$1 and kind='request'",
        [bob],
      ),
    ).toHaveLength(1);
    await asUser(alice, 'update public.follows set accepted=true where follower_id=$1', [bob]);
  });
  it('non consente pubblicazione a nome di un altro utente', async () => {
    await expect(
      asUser(bob, "insert into public.posts(author_id,body) values($1,'Impersonazione')", [alice]),
    ).rejects.toThrow('Accesso negato');
  });
  it('non consente modifiche ai privilegi del profilo', async () => {
    await expect(
      asUser(bob, 'update public.profiles set disabled=false where id=$1', [bob]),
    ).rejects.toThrow('permission denied');
    await expect(
      asUser(bob, 'insert into private.admins(user_id) values($1)', [bob]),
    ).rejects.toThrow('permission denied');
  });
  it('nega messaggi senza follow reciproco', async () => {
    await expect(
      asUser(bob, "insert into public.messages(sender_id,recipient_id,body) values($1,$2,'Ciao')", [
        bob,
        alice,
      ]),
    ).rejects.toThrow('Accesso negato');
  });
  it('consente DM reciproci, invisibili a terzi', async () => {
    await asUser(alice, 'insert into public.follows(follower_id,following_id) values($1,$2)', [
      alice,
      bob,
    ]);
    await asUser(bob, 'update public.follows set accepted=true where follower_id=$1', [alice]);
    await send(bob, alice);
    expect(await asUser(eve, 'select * from public.messages')).toHaveLength(0);
    expect(await asUser(alice, 'select * from public.messages')).toHaveLength(1);
  });
  it('riserva lettura e aggiornamento della notifica al destinatario', async () => {
    const id = crypto.randomUUID();
    await db.query(
      "insert into public.notifications(id,user_id,actor_id,kind) values($1,$2,$3,'mention')",
      [id, bob, alice],
    );
    try {
      expect(await asUser(alice, 'select id from public.notifications where id=$1', [id]))
        .toEqual([]);
      expect(await asUser(alice, 'update public.notifications set read=true where id=$1 returning id', [id]))
        .toEqual([]);
      expect(await asUser(bob, 'select read from public.notifications where id=$1', [id]))
        .toEqual([{ read: false }]);
      expect(await asUser(bob, 'update public.notifications set read=true where id=$1 returning read', [id]))
        .toEqual([{ read: true }]);
    } finally {
      await db.query('delete from public.notifications where id=$1', [id]);
    }
  });
  it('registra le visualizzazioni delle storie senza esporre il pubblico a terzi', async () => {
    const path = bob + '/00000000-0000-4000-8000-000000000991';
    await asUser(
      bob,
      "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,100,'image/webp')",
      [path, bob],
    );
    await db.query(
      "insert into storage.objects(bucket_id,name,metadata) values('media',$1,'{}')",
      [path],
    );
    const [story] = await asUser<{ id: string }>(
      bob,
      "insert into public.posts(author_id,body,kind,media_path) values($1,'Una storia vista','story',$2) returning id",
      [bob, path],
    );
    await asUser(alice, 'insert into public.story_views(story_id,viewer_id) values($1,$2)', [
      story.id,
      alice,
    ]);
    await expect(
      asUser(alice, 'insert into public.story_views(story_id,viewer_id) values($1,$2)', [
        story.id,
        alice,
      ]),
    ).rejects.toThrow();
    await expect(
      asUser(alice, 'insert into public.story_views(story_id,viewer_id) values($1,$2)', [
        story.id,
        eve,
      ]),
    ).rejects.toThrow(/row-level security/);
    await expect(
      asUser(bob, 'insert into public.story_views(story_id,viewer_id) values($1,$2)', [
        story.id,
        bob,
      ]),
    ).rejects.toThrow(/row-level security/);
    expect(
      await asUser<{ viewer_id: string }>(bob, 'select viewer_id from public.story_views'),
    ).toEqual([{ viewer_id: alice }]);
    expect(
      await asUser<{ story_id: string }>(alice, 'select story_id from public.story_views'),
    ).toEqual([{ story_id: story.id }]);
    expect(await asUser(eve, 'select * from public.story_views')).toHaveLength(0);
    await asUser(alice, 'insert into public.story_views(story_id,viewer_id) values($1,$2) on conflict do nothing', [story.id, alice]);
    await db.exec('begin; savepoint before_story_block;');
    try {
      await asUser(bob, 'insert into public.blocks(blocker_id,blocked_id) values($1,$2)', [bob, alice]);
      expect(await asUser(bob, 'select * from public.story_views')).toHaveLength(0);
      expect(await asUser(alice, 'select * from public.story_views')).toHaveLength(0);
      await db.exec('rollback to savepoint before_story_block;');
      await db.query("update public.posts set expires_at=now()-interval '1 second' where id=$1", [story.id]);
      expect(await asUser(bob, 'select * from public.story_views')).toHaveLength(0);
      await db.query('delete from public.posts where id=$1', [story.id]);
      expect((await db.query('select * from public.story_views where story_id=$1', [story.id])).rows).toHaveLength(0);
    } finally {
      await db.exec('rollback; reset role;');
    }
    const indexes = await db.query<{ indexname: string }>(
      "select indexname from pg_indexes where schemaname='public' and tablename='story_views' order by indexname",
    );
    expect(indexes.rows.map((row) => row.indexname)).toEqual([
      'story_views_pkey',
      'story_views_story_time',
      'story_views_viewer_time',
    ]);
    await asUser(bob, 'delete from public.posts where id=$1', [story.id]);
  });
  it('federazione richiede profilo pubblico e consenso esplicito', async () => {
    await expect(
      asUser(alice, 'update public.profiles set federation_enabled=true where id=$1', [alice]),
    ).rejects.toThrow('profiles_federation_requires_public');
    await asUser(
      alice,
      'update public.profiles set is_private=false,federation_enabled=true where id=$1',
      [alice],
    );
    expect(
      await asUser<{ federation_enabled: boolean }>(
        alice,
        'select federation_enabled from public.profiles where id=$1',
        [alice],
      ),
    ).toEqual([{ federation_enabled: true }]);
    await asUser(
      alice,
      'update public.profiles set is_private=true,federation_enabled=false where id=$1',
      [alice],
    );
  });

  it('non espone le chiavi private federate ai membri', async () => {
    await db.query(
      "insert into public.federation_actor_keys(actor_id,public_key_pem,private_key_encrypted) values($1,'-----BEGIN PUBLIC KEY-----test','v1:iv:tag:cipher')",
      [alice],
    );
    await expect(asUser(alice, 'select * from public.federation_actor_keys')).rejects.toThrow(
      'permission denied',
    );
    await expect(
      asUser(
        alice,
        "insert into public.federation_actor_keys(actor_id,public_key_pem,private_key_encrypted) values($1,'-----BEGIN PUBLIC KEY-----x','v1:x:x:x')",
        [bob],
      ),
    ).rejects.toThrow('permission denied');
  });

  it('deduplica Follow federati e applica Undo dello stesso attore', async () => {
    await asUser(
      alice,
      'update public.profiles set is_private=false,federation_enabled=true where id=$1',
      [alice],
    );
    const follow = {
      id: 'https://remote.example/activities/follow-1',
      type: 'Follow',
      actor: 'https://remote.example/users/marta',
      object: 'https://sn.example/ap/actors/alice',
    };
    const reply = {
      id: 'https://sn.example/ap/activities/accept-1',
      type: 'Accept',
      actor: 'https://sn.example/ap/actors/alice',
      object: follow,
    };
    await db.exec('set role service_role');
    try {
      const first = await db.query<{ receive_federated_activity: string }>(
        'select public.receive_federated_activity($1,$2,$3,$4)',
        [alice, follow, 'https://remote.example/inbox', reply],
      );
      const duplicate = await db.query<{ receive_federated_activity: string }>(
        'select public.receive_federated_activity($1,$2,$3,$4)',
        [alice, follow, 'https://remote.example/inbox', reply],
      );
      expect(first.rows[0].receive_federated_activity).toBe('followed');
      expect(duplicate.rows[0].receive_federated_activity).toBe('duplicate');
    } finally {
      await db.exec('reset role');
    }
    expect((await db.query('select * from public.federation_remote_follows')).rows).toHaveLength(1);
    expect((await db.query('select * from private.federation_queue')).rows).toHaveLength(1);
    await db.exec('set role service_role');
    try {
      const claimed = await db.query<{ queue_id: string; attempts: number }>(
        'select queue_id,attempts from public.claim_federation_deliveries(4)',
      );
      expect(claimed.rows).toHaveLength(1);
      expect(claimed.rows[0].attempts).toBe(1);
      await db.query("select public.complete_federation_delivery($1,'delivered',null)", [
        claimed.rows[0].queue_id,
      ]);
    } finally {
      await db.exec('reset role');
    }
    expect(
      (await db.query<{ status: string }>('select status from private.federation_queue')).rows,
    ).toEqual([{ status: 'delivered' }]);

    const create = {
      id: 'https://sn.example/ap/activities/create-1',
      type: 'Create',
      actor: reply.actor,
      object: { id: 'https://sn.example/ap/objects/post-1', type: 'Note' },
    };
    await db.exec('set role service_role');
    try {
      const queued = await db.query<{ enqueue_federated_activity: number }>(
        'select public.enqueue_federated_activity($1,$2,$3)',
        [alice, create.id, create],
      );
      const duplicate = await db.query<{ enqueue_federated_activity: number }>(
        'select public.enqueue_federated_activity($1,$2,$3)',
        [alice, create.id, create],
      );
      expect(queued.rows[0].enqueue_federated_activity).toBe(1);
      expect(duplicate.rows[0].enqueue_federated_activity).toBe(0);
    } finally {
      await db.exec('reset role');
    }
    expect(
      (
        await db.query<{ status: string }>(
          'select status from private.federation_queue order by activity_id',
        )
      ).rows,
    ).toEqual([{ status: 'delivered' }, { status: 'pending' }]);

    const undo = {
      id: 'https://remote.example/activities/undo-1',
      type: 'Undo',
      actor: follow.actor,
      object: follow,
    };
    await db.exec('set role service_role');
    try {
      await db.query('select public.receive_federated_activity($1,$2,$3,$4)', [
        alice,
        undo,
        'https://remote.example/inbox',
        null,
      ]);
    } finally {
      await db.exec('reset role');
    }
    expect((await db.query('select * from public.federation_remote_follows')).rows).toHaveLength(0);

    const secondFollow = { ...follow, id: 'https://remote.example/activities/follow-2' };
    const secondReply = {
      ...reply,
      id: 'https://sn.example/ap/activities/accept-2',
      object: secondFollow,
    };
    await db.exec('set role service_role');
    try {
      await db.query('select public.receive_federated_activity($1,$2,$3,$4)', [
        alice,
        secondFollow,
        'https://remote.example/inbox',
        secondReply,
      ]);
    } finally {
      await db.exec('reset role');
    }
    await asUser(
      alice,
      'update public.profiles set is_private=true,federation_enabled=false where id=$1',
      [alice],
    );
    expect(
      await asUser<{ federation_enabled: boolean }>(
        alice,
        'select federation_enabled from public.profiles where id=$1',
        [alice],
      ),
    ).toEqual([{ federation_enabled: false }]);
    await db.exec('set role service_role');
    try {
      const claimed = await db.query<{ actor_id: string; event_key: string }>(
        'select actor_id,event_key from public.claim_federation_withdrawals(4)',
      );
      expect(claimed.rows).toHaveLength(1);
      const actorDelete = {
        id: `https://sn.example/ap/activities/${claimed.rows[0].event_key}`,
        type: 'Delete',
        actor: reply.actor,
        object: reply.actor,
      };
      const completed = await db.query<{ complete_federation_withdrawal: number }>(
        'select public.complete_federation_withdrawal($1,$2)',
        [claimed.rows[0].actor_id, actorDelete],
      );
      expect(completed.rows[0].complete_federation_withdrawal).toBe(1);
    } finally {
      await db.exec('reset role');
    }
    expect((await db.query('select * from public.federation_remote_follows')).rows).toHaveLength(0);
    expect((await db.query('select * from private.federation_withdrawals')).rows).toHaveLength(0);
  });

  it('registra Like federati, Undo e Reject senza creare profili locali', async () => {
    await asUser(
      alice,
      'update public.profiles set is_private=false,federation_enabled=true where id=$1',
      [alice],
    );
    const post = (
      await db.query<{ id: string; activity_key: string }>(
        'select id,activity_key from public.posts where author_id=$1 order by created_at limit 1',
        [alice],
      )
    ).rows[0];
    const actor = 'https://remote.example/users/marta';
    const inbox = 'https://remote.example/inbox';
    const follow = {
      id: 'https://remote.example/activities/follow-reactions',
      type: 'Follow',
      actor,
      object: 'https://sn.example/ap/actors/alice',
    };
    const accept = {
      id: 'https://sn.example/ap/activities/accept-reactions',
      type: 'Accept',
      actor: follow.object,
      object: follow,
    };
    const like = {
      id: 'https://remote.example/activities/like-1',
      type: 'Like',
      actor,
      object: `https://sn.example/ap/objects/${post.activity_key}`,
    };
    await db.exec('set role service_role');
    try {
      await db.query('select public.receive_federated_activity($1,$2,$3,$4,$5)', [
        alice,
        follow,
        inbox,
        accept,
        null,
      ]);
      const liked = await db.query<{ receive_federated_activity: string }>(
        'select public.receive_federated_activity($1,$2,$3,$4,$5)',
        [alice, like, inbox, null, post.id],
      );
      expect(liked.rows[0].receive_federated_activity).toBe('liked');

      const reject = {
        id: 'https://remote.example/activities/reject-1',
        type: 'Reject',
        actor,
        object: accept.id,
      };
      const rejected = await db.query<{ receive_federated_activity: string }>(
        'select public.receive_federated_activity($1,$2,$3,$4,$5)',
        [alice, reject, inbox, null, null],
      );
      expect(rejected.rows[0].receive_federated_activity).toBe('rejected');

      const undo = {
        id: 'https://remote.example/activities/undo-like-1',
        type: 'Undo',
        actor,
        object: like,
      };
      const undone = await db.query<{ receive_federated_activity: string }>(
        'select public.receive_federated_activity($1,$2,$3,$4,$5)',
        [alice, undo, inbox, null, post.id],
      );
      expect(undone.rows[0].receive_federated_activity).toBe('undone');
    } finally {
      await db.exec('reset role');
    }
    expect((await db.query('select * from public.federation_remote_likes')).rows).toHaveLength(0);
    expect((await db.query('select * from public.federation_rejections')).rows).toHaveLength(1);
    expect(
      (
        await db.query<{ status: string }>(
          'select status from private.federation_queue where activity_id=$1',
          [accept.id],
        )
      ).rows,
    ).toEqual([{ status: 'pending' }]);
    expect((await db.query('select count(*)::integer as count from public.profiles')).rows).toEqual(
      [{ count: 3 }],
    );
    await asUser(
      alice,
      'update public.profiles set is_private=true,federation_enabled=false where id=$1',
      [alice],
    );
  });

  it('conserva Note remote e applica Delete senza esporle ai membri', async () => {
    await asUser(
      alice,
      'update public.profiles set is_private=false,federation_enabled=true where id=$1',
      [alice],
    );
    const actor = 'https://remote.example/users/marta';
    const objectId = 'https://remote.example/notes/remote-1';
    const create = {
      id: 'https://remote.example/activities/create-1',
      type: 'Create',
      actor,
      object: {
        id: objectId,
        type: 'Note',
        attributedTo: actor,
        content: '<p>Pane e fotografie.</p>',
        summary: 'Cibo',
        sensitive: true,
        published: '2026-09-21T10:00:00Z',
      },
    };
    await db.exec('set role service_role');
    try {
      const created = await db.query<{ receive_federated_activity: string }>(
        'select public.receive_federated_activity($1,$2,$3,$4,$5)',
        [alice, create, 'https://remote.example/inbox', null, null],
      );
      expect(created.rows[0].receive_federated_activity).toBe('created');
      const duplicate = await db.query<{ receive_federated_activity: string }>(
        'select public.receive_federated_activity($1,$2,$3,$4,$5)',
        [alice, create, 'https://remote.example/inbox', null, null],
      );
      expect(duplicate.rows[0].receive_federated_activity).toBe('duplicate');

      const update = {
        id: 'https://remote.example/activities/update-1',
        type: 'Update',
        actor,
        object: {
          ...create.object,
          content: '<p>Pane, fotografie e marmellata.</p>',
          summary: null,
          sensitive: false,
        },
      };
      const updated = await db.query<{ receive_federated_activity: string }>(
        'select public.receive_federated_activity($1,$2,$3,$4,$5)',
        [alice, update, 'https://remote.example/inbox', null, null],
      );
      expect(updated.rows[0].receive_federated_activity).toBe('updated');
      expect(
        (
          await db.query<{ content: string; sensitive: boolean; updated_at: Date | null }>(
            'select content,sensitive,updated_at from public.federation_remote_objects where object_id=$1',
            [objectId],
          )
        ).rows,
      ).toEqual([
        {
          content: '<p>Pane, fotografie e marmellata.</p>',
          sensitive: false,
          updated_at: expect.any(Date),
        },
      ]);

      const remove = {
        id: 'https://remote.example/activities/delete-1',
        type: 'Delete',
        actor,
        object: { id: objectId, type: 'Tombstone' },
      };
      const deleted = await db.query<{ receive_federated_activity: string }>(
        'select public.receive_federated_activity($1,$2,$3,$4,$5)',
        [alice, remove, 'https://remote.example/inbox', null, null],
      );
      expect(deleted.rows[0].receive_federated_activity).toBe('deleted');
    } finally {
      await db.exec('reset role');
    }
    expect(
      (
        await db.query<{
          content: string;
          summary: string | null;
          sensitive: boolean;
          deleted_at: Date | null;
        }>(
          'select content,summary,sensitive,deleted_at from public.federation_remote_objects where object_id=$1',
          [objectId],
        )
      ).rows,
    ).toEqual([
      {
        content: '',
        summary: null,
        sensitive: false,
        deleted_at: expect.any(Date),
      },
    ]);
    await expect(asUser(alice, 'select * from public.federation_remote_objects')).rejects.toThrow(
      'permission denied',
    );
    await asUser(
      alice,
      'update public.profiles set is_private=true,federation_enabled=false where id=$1',
      [alice],
    );
  });

  it('segnala e nasconde una Nota federata con una decisione registrata', async () => {
    await asUser(
      alice,
      'update public.profiles set is_private=false,federation_enabled=true where id=$1',
      [alice],
    );
    const actor = 'https://moderation.example/users/noemi';
    const objectId = 'https://moderation.example/notes/1';
    const activity = {
      id: 'https://moderation.example/activities/create-1',
      type: 'Create',
      actor,
      object: {
        id: objectId,
        type: 'Note',
        attributedTo: actor,
        content: '<p>Contenuto da controllare.</p>',
      },
    };
    await db.exec('set role service_role');
    try {
      await db.query('select public.receive_federated_activity($1,$2,$3,$4,$5)', [
        alice,
        activity,
        'https://moderation.example/inbox',
        null,
        null,
      ]);
    } finally {
      await db.exec('reset role');
    }
    await asUser(alice, 'select public.report_federated_object($1,$2)', [
      objectId,
      'Contiene dati personali.',
    ]);
    await expect(
      asUser(alice, 'select public.report_federated_object($1,$2)', [objectId, 'Duplicato.']),
    ).rejects.toThrow('già segnalato');
    await expect(
      asUser(bob, 'select public.report_federated_object($1,$2)', [objectId, 'Non ricevuto.']),
    ).rejects.toThrow('non disponibile');
    let report = (
      await asUser<{ id: string; status: string }>(
        alice,
        'select id,status from public.federation_remote_reports where object_id=$1',
        [objectId],
      )
    )[0];
    await db.query('insert into private.admins(user_id) values($1)', [alice]);
    await asUser(alice, 'select public.moderate_federated_report($1,false)', [report.id]);
    await asUser(alice, 'select public.report_federated_object($1,$2)', [
      objectId,
      'Il contenuto aggiornato espone ancora dati personali.',
    ]);
    report = (
      await asUser<{ id: string; status: string }>(
        alice,
        'select id,status from public.federation_remote_reports where object_id=$1',
        [objectId],
      )
    )[0];
    expect(report.status).toBe('open');
    await asUser(alice, 'select public.moderate_federated_report($1,true)', [report.id]);
    expect(
      await asUser<{ status: string }>(
        alice,
        'select status from public.federation_remote_reports where id=$1',
        [report.id],
      ),
    ).toEqual([{ status: 'hidden' }]);
    expect(
      (
        await db.query<{ hidden_by: string; hidden_at: Date }>(
          'select hidden_by,hidden_at from public.federation_remote_objects where object_id=$1',
          [objectId],
        )
      ).rows,
    ).toEqual([{ hidden_by: alice, hidden_at: expect.any(Date) }]);
    const audit = await asUser<{ action: string; target_id: string }>(
      alice,
      "select action,target_id from public.moderation_audit where target_type='remote_report' and target_id=$1",
      [report.id],
    );
    expect(audit.map((entry) => entry.action).sort()).toEqual([
      'remote_object_hidden',
      'remote_report_dismissed',
    ]);
    expect(audit.every((entry) => entry.target_id === report.id)).toBe(true);
    await db.query(
      "delete from public.moderation_audit where target_type='remote_report' and target_id=$1",
      [report.id],
    );
    await db.query('delete from public.federation_remote_reports where id=$1', [report.id]);
    await db.query('delete from public.federation_remote_objects where object_id=$1', [objectId]);
    await db.query('delete from private.admins where user_id=$1', [alice]);
    await asUser(
      alice,
      'update public.profiles set is_private=true,federation_enabled=false where id=$1',
      [alice],
    );
  });

  it('applica la blocklist federata soltanto dal ruolo di servizio', async () => {
    await db.query('insert into private.admins(user_id) values($1)', [alice]);
    await asUser(
      alice,
      "select public.set_federation_instance_blocked('REMOTE.EXAMPLE.',true,'Abusi federati ripetuti.')",
    );
    expect(
      await asUser<{ hostname: string; reason: string }>(
        alice,
        'select hostname,reason from public.federation_blocked_instances()',
      ),
    ).toEqual([{ hostname: 'remote.example', reason: 'Abusi federati ripetuti.' }]);
    await expect(
      asUser(
        alice,
        "select public.set_federation_instance_blocked('remote.example',true,'Secondo blocco non valido.')",
      ),
    ).rejects.toThrow('già bloccata');
    await expect(
      asUser(
        bob,
        "select public.set_federation_instance_blocked('other.example',true,'Tentativo senza privilegi.')",
      ),
    ).rejects.toThrow('Accesso negato');
    await db.exec('set role service_role');
    try {
      const blocked = await db.query<{ federation_instance_blocked: boolean }>(
        "select public.federation_instance_blocked('REMOTE.EXAMPLE.')",
      );
      expect(blocked.rows[0].federation_instance_blocked).toBe(true);
    } finally {
      await db.exec('reset role');
    }
    await expect(
      asUser(alice, "select public.federation_instance_blocked('remote.example')"),
    ).rejects.toThrow('permission denied');
    await asUser(
      alice,
      "select public.set_federation_instance_blocked('remote.example',false,'Verifica completata: riapertura.')",
    );
    expect(
      (
        await db.query<{ action: string; target_id: string }>(
          "select action,target_id from public.moderation_audit where target_type='instance' order by created_at",
        )
      ).rows,
    ).toEqual([
      { action: 'instance_blocked', target_id: 'remote.example' },
      { action: 'instance_unblocked', target_id: 'remote.example' },
    ]);
    await db.query("delete from public.moderation_audit where target_type='instance'");
    await db.query('delete from private.admins where user_id=$1', [alice]);
  });

  it('protegge la cache delle chiavi remote dai client', async () => {
    await db.exec('set role service_role');
    try {
      await db.query(
        `insert into public.federation_remote_actor_keys(
          key_id,remote_actor,remote_inbox,public_key_pem
        ) values($1,$2,$3,$4)`,
        [
          'https://remote.example/users/marta#main-key',
          'https://remote.example/users/marta',
          'https://remote.example/inbox',
          '-----BEGIN PUBLIC KEY-----test',
        ],
      );
    } finally {
      await db.exec('reset role');
    }
    await expect(
      asUser(alice, 'select * from public.federation_remote_actor_keys'),
    ).rejects.toThrow('permission denied');
  });

  it('limita le attività firmate di un attore remoto senza bloccare i duplicati', async () => {
    const actor = 'https://rate.example/users/noisy';
    await asUser(
      bob,
      'update public.profiles set is_private=false,federation_enabled=true where id=$1',
      [bob],
    );
    await db.exec('set role service_role');
    try {
      await db.query(
        `insert into public.federation_inbox(activity_id,local_actor_id,remote_actor,activity_type)
         select 'https://rate.example/activities/' || value,$1,$2,'Create'
         from generate_series(1,120) value`,
        [bob, actor],
      );
      const duplicate = {
        id: 'https://rate.example/activities/1',
        type: 'Create',
        actor,
        object: {
          id: 'https://rate.example/notes/1',
          type: 'Note',
          attributedTo: actor,
          content: 'Duplicato',
        },
      };
      const repeated = await db.query<{ receive_federated_activity: string }>(
        'select public.receive_federated_activity($1,$2,$3,$4,$5)',
        [bob, duplicate, 'https://rate.example/inbox', null, null],
      );
      expect(repeated.rows[0].receive_federated_activity).toBe('duplicate');
      const excess = {
        ...duplicate,
        id: 'https://rate.example/activities/121',
        object: { ...duplicate.object, id: 'https://rate.example/notes/121' },
      };
      await expect(
        db.query('select public.receive_federated_activity($1,$2,$3,$4,$5)', [
          bob,
          excess,
          'https://rate.example/inbox',
          null,
          null,
        ]),
      ).rejects.toThrow('Limite attività federate superato');
      await db.query('delete from public.federation_inbox where remote_actor=$1', [actor]);
    } finally {
      await db.exec('reset role');
    }
    await asUser(
      bob,
      'update public.profiles set is_private=true,federation_enabled=false where id=$1',
      [bob],
    );
  });

  it('crea gruppi tramite invito e mantiene sempre un admin', async () => {
    const created = await asUser<{ create_chat_group: string }>(
      alice,
      "select public.create_chat_group('Fine settimana')",
    );
    const groupId = created[0].create_chat_group;
    await expect(
      asUser(alice, 'select public.invite_chat_group_member($1,$2)', [groupId, eve]),
    ).rejects.toThrow('Accesso negato');
    await asUser(alice, 'select public.invite_chat_group_member($1,$2)', [groupId, bob]);
    expect(await asUser(bob, 'select * from public.chat_groups')).toHaveLength(0);
    expect(await asUser(bob, 'select * from public.chat_group_invites')).toHaveLength(1);
    await asUser(bob, 'select public.respond_chat_group_invite($1,true)', [groupId]);
    expect(await asUser(bob, 'select * from public.chat_groups')).toHaveLength(1);
    await expect(
      asUser(bob, "select public.rename_chat_group($1,'Altro nome')", [groupId]),
    ).rejects.toThrow('Accesso negato');
    await asUser(alice, 'select public.leave_chat_group($1)', [groupId]);
    const members = await asUser<{ user_id: string; role: string }>(
      bob,
      'select user_id,role from public.chat_group_members where group_id=$1',
      [groupId],
    );
    expect(members).toEqual([{ user_id: bob, role: 'admin' }]);
  });
  it('isola le cerchie, richiede un invito reciproco e limita i post ai membri', async () => {
    const created = await asUser<{ create_circle: string }>(
      alice,
      "select public.create_circle('Tavolo lungo','Cene e gite',null)",
    );
    const circleId = created[0].create_circle;
    const circleImage = `${alice}/${crypto.randomUUID()}`;
    await asUser(
      alice,
      "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,100,'image/webp')",
      [circleImage, alice],
    );
    await db.query(
      `insert into storage.objects(bucket_id,name,metadata) values('media',$1,'{"size":100,"mimetype":"image/webp"}')`,
      [circleImage],
    );
    await expect(
      asUser(alice, 'select public.invite_circle_member($1,$2)', [circleId, eve]),
    ).rejects.toThrow('contatti reciproci');
    await expect(asUser(bob, 'select * from public.circles')).resolves.toHaveLength(0);
    await asUser(alice, 'select public.invite_circle_member($1,$2)', [circleId, bob]);
    expect(await asUser(bob, 'select * from public.circles where id=$1', [circleId])).toHaveLength(
      1,
    );
    expect(
      await asUser<{ status: string }>(
        bob,
        'select status from public.circle_members where circle_id=$1 and user_id=$2',
        [circleId, bob],
      ),
    ).toEqual([{ status: 'invited' }]);
    await asUser(bob, 'select public.respond_circle_invite($1,true)', [circleId]);
    await expect(
      asUser(bob, "select public.update_circle($1,'Nome negato','',null)", [circleId]),
    ).rejects.toThrow('Accesso negato');
    await asUser(
      alice,
      "select public.update_circle($1,'Tavolo grande','Cene, gite e cinema',$2)",
      [circleId, circleImage],
    );
    expect(
      await asUser<{ name: string; description: string; image_path: string }>(
        bob,
        'select name,description,image_path from public.circles where id=$1',
        [circleId],
      ),
    ).toEqual([
      { name: 'Tavolo grande', description: 'Cene, gite e cinema', image_path: circleImage },
    ]);
    expect(
      await asUser(bob, 'select name from storage.objects where name=$1', [circleImage]),
    ).toEqual([{ name: circleImage }]);
    expect(
      await asUser(eve, 'select name from storage.objects where name=$1', [circleImage]),
    ).toEqual([]);
    await asUser(alice, "select public.set_circle_member_role($1,$2,'admin')", [circleId, bob]);
    await asUser(alice, "select public.set_circle_member_role($1,$2,'member')", [circleId, bob]);
    await expect(
      asUser(alice, "select public.set_circle_member_role($1,$2,'member')", [circleId, alice]),
    ).rejects.toThrow('Accesso negato');
    const posted = await asUser<{ create_circle_post: string }>(
      alice,
      "select public.create_circle_post(array[$1]::uuid[],'Solo per noi','',null,'')",
      [circleId],
    );
    const postId = posted[0].create_circle_post;
    expect(await asUser(bob, 'select * from public.posts where id=$1', [postId])).toHaveLength(1);
    expect(await asUser(eve, 'select * from public.posts where id=$1', [postId])).toHaveLength(0);
    const carouselPaths = [`${alice}/${crypto.randomUUID()}`, `${alice}/${crypto.randomUUID()}`];
    for (const path of carouselPaths) {
      await asUser(
        alice,
        "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,100,'image/png')",
        [path, alice],
      );
      await db.query(
        `insert into storage.objects(bucket_id,name,metadata) values('media',$1,'{"size":100,"mimetype":"image/png"}')`,
        [path],
      );
    }
    const carousel = await asUser<{ create_circle_post_with_media: string }>(
      alice,
      `select public.create_circle_post_with_media(
        array[$1]::uuid[],'Due fotografie','',jsonb_build_array(
          jsonb_build_object('media_path',$2::text,'media_type','image/png','alt','Prima','caption','Mattina'),
          jsonb_build_object('media_path',$3::text,'media_type','image/png','alt','Seconda','caption','Sera')
        ))`,
      [circleId, ...carouselPaths],
    );
    const carouselId = carousel[0].create_circle_post_with_media;
    expect(
      await asUser<{ media_path: string; caption: string; position: number }>(
        bob,
        'select media_path,caption,position from public.post_media where post_id=$1 order by position',
        [carouselId],
      ),
    ).toEqual([
      { media_path: carouselPaths[0], caption: 'Mattina', position: 0 },
      { media_path: carouselPaths[1], caption: 'Sera', position: 1 },
    ]);
    await expect(
      asUser(eve, 'select * from public.post_media where post_id=$1', [carouselId]),
    ).resolves.toHaveLength(0);
    const aliceExtra = `${alice}/${crypto.randomUUID()}`;
    const bobExtra = `${bob}/${crypto.randomUUID()}`;
    for (const [owner, path] of [[alice, aliceExtra], [bob, bobExtra]]) {
      await asUser(owner, "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,100,'image/png')", [path, owner]);
      await db.query(
        `insert into storage.objects(bucket_id,name,metadata) values('media',$1,'{"size":100,"mimetype":"image/png"}')`,
        [path],
      );
    }
    const addPhoto = 'insert into public.post_media(post_id,owner_id,media_path,position) values($1,$2,$3,2)';
    await expect(asUser(bob, addPhoto, [carouselId, bob, bobExtra])).rejects.toThrow(/row-level security/i);
    await expect(asUser(alice, addPhoto, [carouselId, alice, bobExtra])).rejects.toThrow(/row-level security/i);
    await expect(asUser(alice, addPhoto, [carouselId, alice, aliceExtra])).resolves.toEqual([]);
    const polled = await asUser<{ create_circle_poll: string }>(
      alice,
      "select public.create_circle_poll(array[$1]::uuid[],'Che cosa portiamo?','',array['Pane','Frutta'],86400)",
      [circleId],
    );
    const pollId = polled[0].create_circle_poll;
    expect(await asUser(bob, 'select * from public.polls where post_id=$1', [pollId])).toHaveLength(
      1,
    );
    expect(await asUser(eve, 'select * from public.polls where post_id=$1', [pollId])).toHaveLength(
      0,
    );
    await expect(
      asUser(eve, 'insert into public.circle_members(circle_id,user_id,status) values($1,$2,$3)', [
        circleId,
        eve,
        'active',
      ]),
    ).rejects.toThrow('permission denied');
    await asUser(alice, 'select public.remove_circle_member($1,$2)', [circleId, bob]);
    expect(await asUser(bob, 'select * from public.posts where id=$1', [postId])).toHaveLength(0);
    expect(await asUser(bob, 'select * from public.polls where post_id=$1', [pollId])).toHaveLength(
      0,
    );
    await asUser(alice, 'select public.delete_circle($1)', [circleId]);
    expect(
      (await db.query('select id from public.posts where id in($1,$2)', [postId, pollId])).rows,
    ).toEqual([]);
    expect((await db.query('select id from public.circles where id=$1', [circleId])).rows).toEqual(
      [],
    );
  });
  it('isola gli eventi delle cerchie e rende idempotenti le risposte', async () => {
    const circle = await asUser<{ create_circle: string }>(
      alice,
      "select public.create_circle('Cinema','Proiezioni',null)",
    );
    const circleId = circle[0].create_circle;
    await asUser(alice, 'select public.invite_circle_member($1,$2)', [circleId, bob]);
    await asUser(bob, 'select public.respond_circle_invite($1,true)', [circleId]);
    const start = new Date(Date.now() + 86400000).toISOString();
    const finish = new Date(Date.now() + 90000000).toISOString();
    const created = await asUser<{ create_event: string }>(
      alice,
      "select public.create_event('Film insieme','Portate una coperta','Cortile',$1,$2,$3,2)",
      [start, finish, circleId],
    );
    const eventId = created[0].create_event;
    expect(await asUser(bob, 'select title from public.events where id=$1', [eventId])).toEqual([
      { title: 'Film insieme' },
    ]);
    expect(await asUser(eve, 'select title from public.events where id=$1', [eventId])).toEqual([]);
    await asUser(bob, "select public.respond_event($1,'going')", [eventId]);
    await asUser(bob, "select public.respond_event($1,'going')", [eventId]);
    await asUser(bob, "select public.create_event_update($1,'comment','Porto le sedie')", [
      eventId,
    ]);
    await expect(
      asUser(bob, "select public.create_event_update($1,'update','Cambio programma')", [eventId]),
    ).rejects.toThrow('Aggiornamento non disponibile');
    await asUser(alice, "select public.create_event_update($1,'update','Iniziamo alle nove')", [
      eventId,
    ]);
    expect(
      await asUser<{ body: string }>(
        bob,
        'select body from public.event_updates where event_id=$1 order by created_at,id',
        [eventId],
      ),
    ).toEqual([{ body: 'Porto le sedie' }, { body: 'Iniziamo alle nove' }]);
    expect(
      await asUser<{ kind: string }>(
        bob,
        'select kind from public.notifications where event_id=$1',
        [eventId],
      ),
    ).toEqual([{ kind: 'event_update' }]);
    expect(
      await asUser<{ response: string }>(
        alice,
        'select response from public.event_responses where event_id=$1 order by user_id',
        [eventId],
      ),
    ).toEqual([{ response: 'going' }, { response: 'going' }]);
    await expect(asUser(eve, "select public.respond_event($1,'maybe')", [eventId])).rejects.toThrow(
      'Evento non disponibile',
    );
    await asUser(alice, 'select public.cancel_event($1)', [eventId]);
    await expect(asUser(bob, "select public.respond_event($1,'maybe')", [eventId])).rejects.toThrow(
      'risposte sono chiuse',
    );
  });
  it('modifica i dettagli solo all’organizzatore e apre l’album dopo l’inizio', async () => {
    await asUser(
      bob,
      'insert into public.follows(follower_id,following_id) values($1,$2) on conflict do nothing',
      [bob, alice],
    );
    await asUser(alice, 'update public.follows set accepted=true where follower_id=$1', [bob]);
    await asUser(
      alice,
      'insert into public.follows(follower_id,following_id) values($1,$2) on conflict do nothing',
      [alice, bob],
    );
    await asUser(bob, 'update public.follows set accepted=true where follower_id=$1', [alice]);

    const circle = await asUser<{ create_circle: string }>(
      alice,
      "select public.create_circle('Album','Foto condivise',null)",
    );
    const circleId = circle[0].create_circle;
    await asUser(alice, 'select public.invite_circle_member($1,$2)', [circleId, bob]);
    await asUser(bob, 'select public.respond_circle_invite($1,true)', [circleId]);

    const started = new Date(Date.now() - 3600000).toISOString();
    const eventId = crypto.randomUUID();
    await db.query(
      "insert into public.events(id,organizer_id,circle_id,title,description,location,starts_at) values($1,$2,$3,'Gita','Panini','Pratino',$4)",
      [eventId, alice, circleId, started],
    );

    const aliceShot = `${alice}/${crypto.randomUUID()}`;
    const bobShot = `${bob}/${crypto.randomUUID()}`;
    for (const [owner, path] of [
      [alice, aliceShot],
      [bob, bobShot],
    ] as const) {
      await asUser(
        owner,
        "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,100,'image/webp')",
        [path, owner],
      );
      await db.query(
        `insert into storage.objects(bucket_id,name,metadata) values('media',$1,'{"size":100,"mimetype":"image/webp"}')`,
        [path],
      );
    }

    // L'album resta chiuso finché non si conferma la partecipazione.
    await expect(
      asUser(bob, 'select public.add_event_photo($1,$2,null)', [eventId, bobShot]),
    ).rejects.toThrow('Album non disponibile');
    await asUser(bob, "select public.respond_event($1,'going')", [eventId]);
    const bobPhoto = await asUser<{ add_event_photo: string }>(
      bob,
      'select public.add_event_photo($1,$2,$3)',
      [eventId, bobShot, 'Il pratino'],
    );
    const bobPhotoId = bobPhoto[0].add_event_photo;
    const alicePhoto = await asUser<{ add_event_photo: string }>(
      alice,
      'select public.add_event_photo($1,$2,null)',
      [eventId, aliceShot],
    );
    const alicePhotoId = alicePhoto[0].add_event_photo;

    // Fuori dalla cerchia l'album non è visibile né modificabile.
    await expect(
      asUser(eve, 'select public.add_event_photo($1,$2,null)', [eventId, bobShot]),
    ).rejects.toThrow('Album non disponibile');
    expect(
      await asUser(bob, 'select id from public.event_photos where event_id=$1', [eventId]),
    ).toHaveLength(2);
    expect(
      await asUser(eve, 'select id from public.event_photos where event_id=$1', [eventId]),
    ).toHaveLength(0);
    expect(await asUser(bob, 'select name from storage.objects where name=$1', [bobShot])).toEqual([
      { name: bobShot },
    ]);
    expect(await asUser(eve, 'select name from storage.objects where name=$1', [bobShot])).toEqual(
      [],
    );

    // Solo l'autore o l'organizzatore possono rimuovere una foto.
    await expect(
      asUser(bob, 'select public.remove_event_photo($1)', [alicePhotoId]),
    ).rejects.toThrow('Accesso negato');
    await asUser(bob, 'select public.remove_event_photo($1)', [bobPhotoId]);
    expect(
      await asUser(bob, 'select id from public.event_photos where event_id=$1', [eventId]),
    ).toHaveLength(1);

    // Modifica dei dettagli: riservata all'organizzatore, senza notifica per i soli testi.
    await expect(
      asUser(bob, "select public.update_event($1,'Gita','Panini','Pratino',$2,null,$3,null)", [
        eventId,
        started,
        circleId,
      ]),
    ).rejects.toThrow('Accesso negato');
    await asUser(
      alice,
      "select public.update_event($1,'Gita','Panini e acqua','Pratino',$2,null,$3,null)",
      [eventId, started, circleId],
    );
    expect(
      await asUser<{ description: string }>(
        bob,
        'select description from public.events where id=$1',
        [eventId],
      ),
    ).toEqual([{ description: 'Panini e acqua' }]);
    expect(
      await asUser(bob, 'select kind from public.notifications where event_id=$1', [eventId]),
    ).toHaveLength(0);

    // Una variazione sostanziale di data produce una sola notifica per i partecipanti.
    const future = new Date(Date.now() + 86400000).toISOString();
    const later = new Date(Date.now() + 90000000).toISOString();
    const futureEvent = await asUser<{ create_event: string }>(
      alice,
      "select public.create_event('Pranzo','Tavolata','Casa',$1,null,$2,null)",
      [future, circleId],
    );
    const futureId = futureEvent[0].create_event;
    await asUser(bob, "select public.respond_event($1,'going')", [futureId]);
    await expect(
      asUser(alice, 'select public.add_event_photo($1,$2,null)', [futureId, aliceShot]),
    ).rejects.toThrow('Album non disponibile');
    await asUser(
      alice,
      "select public.update_event($1,'Pranzo','Tavolata','Casa',$2,null,$3,null)",
      [futureId, later, circleId],
    );
    expect(
      await asUser<{ kind: string }>(
        bob,
        'select kind from public.notifications where event_id=$1',
        [futureId],
      ),
    ).toEqual([{ kind: 'event_update' }]);
  });
  it('salva messaggi di gruppo cifrati solo per membri e dispositivi correnti', async () => {
    const created = await asUser<{ create_chat_group: string }>(
      alice,
      "select public.create_chat_group('Cena')",
    );
    const groupId = created[0].create_chat_group;
    await asUser(alice, 'select public.invite_chat_group_member($1,$2)', [groupId, bob]);
    await asUser(bob, 'select public.respond_chat_group_invite($1,true)', [groupId]);
    const context: GroupChatContext = {
      id: crypto.randomUUID(),
      sender_id: alice,
      group_id: groupId,
      recipient_ids: [alice, bob],
      expires_at: null,
      revision: 0,
    };
    const packet = await sealGroup(
      devices[alice],
      [devices[alice], devices[bob]],
      context,
      'A che ora?',
    );
    await asUser(
      alice,
      'insert into public.chat_group_messages(id,group_id,sender_id,encrypted) values($1,$2,$3,$4)',
      [context.id, groupId, alice, packet],
    );
    expect(
      await asUser<{ actor_id: string; group_id: string; kind: string }>(
        bob,
        "select actor_id,group_id,kind from public.notifications where kind='group_message' and group_id=$1",
        [groupId],
      ),
    ).toEqual([{ actor_id: alice, group_id: groupId, kind: 'group_message' }]);
    const ordered = await asUser<{ id: string }>(
      alice,
      'select id from public.chat_groups order by updated_at desc',
    );
    expect(ordered[0].id).toBe(groupId);
    expect(
      await asUser(bob, 'select * from public.chat_group_messages where id=$1', [context.id]),
    ).toHaveLength(1);
    expect(
      await asUser(eve, 'select * from public.chat_group_messages where id=$1', [context.id]),
    ).toHaveLength(0);
    await asUser(bob, 'select public.acknowledge_group_message($1,true)', [context.id]);
    const receipts = await asUser<{ read_at: string | null }>(
      alice,
      'select read_at from public.chat_group_message_receipts where message_id=$1',
      [context.id],
    );
    expect(receipts[0].read_at).not.toBeNull();
    const secondContext = { ...context, id: crypto.randomUUID() };
    const tampered = await sealGroup(
      devices[alice],
      [devices[alice], devices[bob]],
      secondContext,
      'Secondo invio',
    );
    delete tampered.keys[devices[bob].id];
    await expect(
      asUser(
        alice,
        'insert into public.chat_group_messages(id,group_id,sender_id,encrypted) values($1,$2,$3,$4)',
        [secondContext.id, groupId, alice, tampered],
      ),
    ).rejects.toThrow('Elenco dispositivi cambiato');
  });
  it('impone scadenze consentite nel database e nasconde messaggi e media scaduti', async () => {
    await expect(send(bob, alice, 42)).rejects.toThrow();
    const path = bob + '/00000000-0000-4000-8000-000000000557';
    await asUser(
      bob,
      "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,100,'application/octet-stream')",
      [path, bob],
    );
    await db.query(
      `insert into storage.objects(bucket_id,name,metadata) values('media',$1,'{"size":100,"mimetype":"application/octet-stream"}')`,
      [path],
    );
    await send(bob, alice, 3600, path);
    const [message] = await asUser<{
      expires_at: string;
      created_at: string;
      media_type: string;
      ttl_seconds: number;
      matches_sealed_expiry: boolean;
    }>(
      alice,
      "select expires_at, created_at, media_type, ttl_seconds, expires_at=(encrypted->'context'->>'expires_at')::timestamptz as matches_sealed_expiry from public.messages where media_path=$1",
      [path],
    );
    expect(message.media_type).toBe('application/octet-stream');
    expect(message.ttl_seconds).toBe(3600);
    expect(message.matches_sealed_expiry).toBe(true);
    const remaining = Date.parse(message.expires_at) - Date.parse(message.created_at);
    expect(remaining).toBeGreaterThan(0);
    expect(remaining).toBeLessThanOrEqual(3610000);
    expect(await asUser(alice, 'select * from storage.objects where name=$1', [path])).toHaveLength(
      1,
    );
    expect(await asUser(eve, 'select * from storage.objects where name=$1', [path])).toHaveLength(
      0,
    );
    await expect(
      asUser(
        bob,
        "insert into public.posts(author_id,body,media_path) values($1,'Riutilizzo',$2)",
        [bob, path],
      ),
    ).rejects.toThrow('File già usato in chat');
    await db.query(
      "update public.messages set expires_at=now()-interval '1 second' where media_path=$1",
      [path],
    );
    expect(
      await asUser(alice, 'select * from public.messages where media_path=$1', [path]),
    ).toHaveLength(0);
    expect(await asUser(bob, 'select * from storage.objects where name=$1', [path])).toHaveLength(
      0,
    );
    expect(await asUser(alice, 'select * from storage.objects where name=$1', [path])).toHaveLength(
      0,
    );
  });
  it('rifiuta nuovi messaggi in chiaro e consegne simulate da estranei', async () => {
    await expect(
      asUser(
        bob,
        "insert into public.messages(sender_id,recipient_id,body) values($1,$2,'In chiaro')",
        [bob, alice],
      ),
    ).rejects.toThrow('cifratura end-to-end');
    const id = await send(bob, alice, 3600, null, 'device');
    await expect(asUser(eve, 'delete from public.messages where id=$1', [id])).rejects.toThrow(
      'permission denied',
    );
    expect(await asUser(alice, 'select * from public.messages where id=$1', [id])).toHaveLength(1);
    await expect(asUser(bob, 'delete from public.messages where id=$1', [id])).rejects.toThrow(
      'permission denied',
    );
    expect(await asUser(alice, 'select * from public.messages where id=$1', [id])).toHaveLength(1);
    await asUser(alice, 'select public.acknowledge_chat_revision($1,0)', [id]);
    expect(await asUser(alice, 'select * from public.messages where id=$1', [id])).toHaveLength(0);
  });
  it('la conferma di consegna revoca subito il blob solo del destinatario', async () => {
    const path = bob + '/' + crypto.randomUUID();
    await asUser(
      bob,
      "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,100,'application/octet-stream')",
      [path, bob],
    );
    await db.query(
      `insert into storage.objects(bucket_id,name,metadata) values('media',$1,'{"size":100,"mimetype":"application/octet-stream"}')`,
      [path],
    );
    const id = await send(bob, alice, 3600, path, 'device');
    await expect(
      asUser(eve, 'select public.acknowledge_chat_revision($1,0)', [id]),
    ).rejects.toThrow('Accesso negato');
    expect(await asUser(bob, 'select * from storage.objects where name=$1', [path])).toHaveLength(
      1,
    );
    await asUser(alice, 'select public.acknowledge_chat_revision($1,0)', [id]);
    expect(await asUser(bob, 'select * from storage.objects where name=$1', [path])).toHaveLength(
      0,
    );
    expect(await asUser(alice, 'select * from public.messages where id=$1', [id])).toHaveLength(0);
  });
  it('nega sostituzione delle chiavi e registrazione a nome altrui', async () => {
    await expect(
      asUser(bob, "update public.chat_devices set label='Falso' where user_id=$1", [alice]),
    ).rejects.toThrow('permission denied');
    await expect(
      asUser(
        bob,
        'insert into public.chat_devices(id,user_id,public_key,label) values($1,$2,$3,$4)',
        [crypto.randomUUID(), alice, devices[alice].public_key, 'Falso'],
      ),
    ).rejects.toThrow('Accesso negato');
    expect(
      await asUser(eve, 'select * from public.chat_devices where user_id=$1', [alice]),
    ).toHaveLength(0);
  });
  it('lega like e commenti alla visibilità del post', async () => {
    const posts = await asUser<{ id: string }>(alice, 'select id from public.posts');
    await expect(
      asUser(eve, 'insert into public.likes(user_id,post_id) values($1,$2)', [eve, posts[0].id]),
    ).rejects.toThrow('row-level security');
    await asUser(bob, 'insert into public.likes(user_id,post_id) values($1,$2)', [
      bob,
      posts[0].id,
    ]);
    expect(
      await asUser(alice, "select * from public.notifications where kind='likes'"),
    ).toHaveLength(1);
  });
  it('un membro non può fabbricare notifiche o leggere inviti', async () => {
    await expect(
      asUser(
        bob,
        "insert into public.notifications(user_id,actor_id,kind) values($1,$2,'follow')",
        [alice, eve],
      ),
    ).rejects.toThrow('permission denied');
    await expect(asUser(bob, 'select * from private.invites')).rejects.toThrow('permission denied');
  });
  it('rifiuta allegati di altri autori o non caricati', async () => {
    await expect(
      asUser(bob, "insert into public.posts(author_id,body,media_path) values($1,'file',$2)", [
        bob,
        alice + '/00000000-0000-4000-8000-000000000888',
      ]),
    ).rejects.toThrow('File non disponibile');
  });
  it('impone quote e riserva spazio prima di accettare un oggetto', async () => {
    await expect(
      asUser(
        bob,
        "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,3145729,'image/webp')",
        [bob + '/00000000-0000-4000-8000-000000000444', bob],
      ),
    ).rejects.toThrow();
    await expect(
      asUser(
        bob,
        'insert into storage.objects(bucket_id,name,metadata) values(\'media\',$1,\'{"size":100,"mimetype":"image/webp"}\')',
        [bob + '/00000000-0000-4000-8000-000000000555'],
      ),
    ).rejects.toThrow('row-level security');
  });
  it('accetta video fino a 20 MB conservando limiti immagini e quote aggregate', async () => {
    const path = bob + '/' + crypto.randomUUID();
    try {
      await asUser(bob, "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,20000000,'video/mp4')", [path, bob]);
      await expect(asUser(bob, "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,20000001,'video/mp4')", [bob + '/' + crypto.randomUUID(), bob])).rejects.toThrow();
      await expect(asUser(bob, "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,3145729,'image/jpeg')", [bob + '/' + crypto.randomUUID(), bob])).rejects.toThrow();
      const bucket = await db.query<{file_size_limit: number}>("select file_size_limit from storage.buckets where id='media'");
      expect(Number(bucket.rows[0].file_size_limit)).toBe(20_000_000);
    } finally {
      await db.query('delete from public.media_assets where path=$1', [path]);
    }
  });
  it('il server conserva un file riservato senza dipendere dai metadati interni di Storage', async () => {
    const path = bob + '/00000000-0000-4000-8000-000000000556';
    await asUser(
      bob,
      "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,100,'image/webp')",
      [path, bob],
    );
    await db.query(
      "insert into storage.objects(bucket_id,name,metadata) values('media',$1,'{}')",
      [path],
    );
    await asUser(bob, 'update storage.objects set metadata=\'{"size":200}\' where name=$1', [path]);
    const r = await db.query<{ metadata: Record<string, never> }>(
      'select metadata from storage.objects where name=$1',
      [path],
    );
    expect(r.rows[0].metadata).toEqual({});
    await expect(
      asUser(bob, 'delete from public.media_assets where path=$1', [path]),
    ).rejects.toThrow('permission denied');
  });
  it('nasconde le storie scadute anche al proprietario', async () => {
    const path = bob + '/00000000-0000-4000-8000-000000000556';
    await asUser(
      bob,
      "insert into public.posts(author_id,body,kind,media_path) values($1,'Una storia','story',$2)",
      [bob, path],
    );
    await db.query(
      "update public.posts set expires_at=now()-interval '1 second' where kind='story'",
    );
    expect(await asUser(bob, "select * from public.posts where kind='story'")).toHaveLength(0);
  });
  it('indicizza la ricerca italiana senza superare la visibilità dei post', async () => {
    const indexes = await db.query<{ indexname: string }>(
      "select indexname from pg_indexes where schemaname='public' and tablename='posts' and indexname='posts_body_full_text'",
    );
    expect(indexes.rows).toHaveLength(1);
    const query =
      "select id from public.posts where to_tsvector('italian',body) @@ websearch_to_tsquery('italian',$1)";
    expect(await asUser(bob, query, ['follower'])).toHaveLength(1);
    expect(await asUser(eve, query, ['follower'])).toHaveLength(0);
  });
  it('le note rispettano la privacy del post e solo un moderatore può pubblicarle', async () => {
    const [{ id: post }] = await asUser<{ id: string }>(
      alice,
      'select id from public.posts where author_id=$1',
      [alice],
    );
    await expect(
      asUser(
        eve,
        'insert into public.community_notes(post_id,author_id,body,sources) values($1,$2,$3,$4)',
        [post, eve, 'Nota su un post privato non accessibile.', ['https://example.org/fonte']],
      ),
    ).rejects.toThrow('Accesso negato');
    await expect(
      asUser(
        bob,
        'insert into public.community_notes(post_id,author_id,body,sources) values($1,$2,$3,$4)',
        [post, bob, 'Una fonte non sicura non va accettata.', ['javascript:alert(1)']],
      ),
    ).rejects.toThrow('HTTPS');
    await asUser(
      bob,
      'insert into public.community_notes(post_id,author_id,body,sources) values($1,$2,$3,$4)',
      [
        post,
        bob,
        'La fonte aggiunge contesto a questa affermazione.',
        ['https://example.org/fonte'],
      ],
    );
    const [{ id }] = await asUser<{ id: string }>(
      bob,
      'select id from public.community_notes where post_id=$1',
      [post],
    );
    expect(await asUser(alice, 'select * from public.community_notes')).toHaveLength(0);
    await expect(
      asUser(bob, 'select public.review_community_note($1,true,$2)', [
        id,
        'Fonte controllata e coerente.',
      ]),
    ).rejects.toThrow('Accesso negato');
    await expect(
      asUser(bob, "update public.community_notes set status='approved' where id=$1", [id]),
    ).rejects.toThrow('permission denied');
    await db.query('insert into private.admins(user_id) values($1)', [eve]);
    expect(
      await asUser(eve, 'select * from public.community_notes where id=$1', [id]),
    ).toHaveLength(1);
    await expect(
      asUser(eve, 'select public.review_community_note($1,true,$2)', [id, 'ok']),
    ).rejects.toThrow('Motiva');
    await asUser(eve, 'select public.review_community_note($1,true,$2)', [
      id,
      'Fonte verificata, aggiunge contesto.',
    ]);
    expect(
      await asUser(alice, "select * from public.community_notes where status='approved'"),
    ).toHaveLength(1);
    expect(await asUser(alice, 'select * from public.posts where id=$1', [post])).toHaveLength(1);
    await db.query('delete from private.admins where user_id=$1', [eve]);
    expect(await asUser(eve, 'select * from public.community_notes')).toHaveLength(0);
    expect(
      await asUser(bob, "select * from public.notifications where kind='note_approved'"),
    ).toHaveLength(1);
  });
  it('registra decisioni di moderazione e impedisce aggiornamenti fuori dalla RPC', async () => {
    await asUser(alice, "insert into public.posts(author_id,body) values($1,'Post per audit')", [
      alice,
    ]);
    const [{ id: post }] = await asUser<{ id: string }>(
      alice,
      "select id from public.posts where author_id=$1 and body='Post per audit'",
      [alice],
    );
    await asUser(bob, 'insert into public.reports(reporter_id,post_id,reason) values($1,$2,$3)', [
      bob,
      post,
      'Contenuto da controllare.',
    ]);
    const [{ id: report }] = await asUser<{ id: string }>(
      bob,
      "select id from public.reports where status='open' order by created_at desc limit 1",
    );
    await expect(
      asUser(bob, "update public.reports set status='dismissed' where id=$1", [report]),
    ).rejects.toThrow('permission denied');
    await expect(asUser(bob, 'select public.moderate_report($1,true)', [report])).rejects.toThrow(
      'Accesso negato',
    );
    await db.query('insert into private.admins(user_id) values($1)', [eve]);
    await asUser(eve, 'select public.moderate_report($1,true)', [report]);
    const audit = await asUser<{ action: string; target_id: string }>(
      eve,
      'select action,target_id from public.moderation_audit order by created_at',
    );
    expect(audit.map((row) => row.action)).toEqual(['note_approved', 'post_removed']);
    expect(audit.at(-1)?.target_id).toBe(post);
    expect(await asUser(bob, 'select * from public.moderation_audit')).toHaveLength(0);
    await db.query('delete from private.admins where user_id=$1', [eve]);
  });
  it('sospende gli account immediatamente e registra il ripristino', async () => {
    await db.query('insert into private.admins(user_id) values($1)', [eve]);
    await expect(
      asUser(bob, 'select public.set_account_disabled($1,true,$2)', [
        alice,
        'Violazione verificata delle regole.',
      ]),
    ).rejects.toThrow('Accesso negato');
    await expect(
      asUser(eve, 'select public.set_account_disabled($1,true,$2)', [
        eve,
        'Tentativo non consentito.',
      ]),
    ).rejects.toThrow('Accesso negato');
    await expect(
      asUser(eve, 'select public.set_account_disabled($1,true,$2)', [bob, 'breve']),
    ).rejects.toThrow('Motiva');
    await asUser(eve, 'select public.set_account_disabled($1,true,$2)', [
      bob,
      'Violazione verificata delle regole.',
    ]);
    expect(await asUser(bob, 'select * from public.profiles where id=$1', [bob])).toHaveLength(0);
    const accounts = await asUser<{ id: string; disabled: boolean }>(
      eve,
      'select id,disabled from public.moderation_accounts() where id=$1',
      [bob],
    );
    expect(accounts).toEqual([{ id: bob, disabled: true }]);
    await asUser(eve, 'select public.set_account_disabled($1,false,$2)', [
      bob,
      'Verifica completata, accesso ripristinato.',
    ]);
    expect(await asUser(bob, 'select * from public.profiles where id=$1', [bob])).toHaveLength(1);
    const audit = await asUser<{ action: string; reason: string }>(
      eve,
      "select action,reason from public.moderation_audit where target_type='account' and target_id=$1 order by created_at",
      [bob],
    );
    expect(audit.map((entry) => entry.action)).toEqual(['account_suspended', 'account_restored']);
    expect(audit.map((entry) => entry.reason)).toEqual([
      'Violazione verificata delle regole.',
      'Verifica completata, accesso ripristinato.',
    ]);
    await db.query('delete from private.admins where user_id=$1', [eve]);
  });
  it('applica tutte le durate, protegge la scadenza e riabilita automaticamente alla scadenza', async () => {
    await db.query('insert into private.admins(user_id) values($1)', [eve]);
    try {
      await expect(
        asUser(bob, 'select public.set_account_ban($1,true,$2,$3)', [
          alice,
          'Tentativo non consentito.',
          '3_days',
        ]),
      ).rejects.toThrow('Accesso negato');
      await expect(
        asUser(eve, 'select public.set_account_ban($1,true,$2,$3)', [
          eve,
          'Tentativo non consentito.',
          '3_days',
        ]),
      ).rejects.toThrow('Accesso negato');
      await expect(
        asUser(eve, 'select public.set_account_ban($1,true,$2,$3)', [
          bob,
          'Violazione delle regole.',
          '2_days',
        ]),
      ).rejects.toThrow('Durata');
      await expect(
        asUser(eve, 'select public.set_account_ban($1,true,$2,$3)', [bob, 'breve', '3_days']),
      ).rejects.toThrow('Motiva');
      await expect(
        asUser(bob, 'update public.profiles set banned_until=null where id=$1', [bob]),
      ).rejects.toThrow('permission denied');
      for (const [duration, interval] of [
        ['3_days', '72 hours'],
        ['1_month', '1 month'],
        ['6_months', '6 months'],
        ['1_year', '1 year'],
        ['permanent', null],
      ]) {
        await asUser(eve, 'select public.set_account_ban($1,true,$2,$3)', [
          bob,
          'Violazione verificata delle regole.',
          duration,
        ]);
        const [account] = await asUser<{ disabled: boolean; ban_expires_at: Date | null }>(
          eve,
          'select disabled,ban_expires_at from public.moderation_accounts() where id=$1',
          [bob],
        );
        expect(account.disabled).toBe(true);
        expect(account.ban_expires_at === null).toBe(duration === 'permanent');
        expect(await asUser(bob, 'select * from public.profiles')).toHaveLength(0);
        expect(
          await asUser(alice, 'select * from public.profiles where id=$1', [bob]),
        ).toHaveLength(0);
        await expect(
          asUser(bob, "insert into public.posts(author_id,body) values($1,'Non consentito')", [
            bob,
          ]),
        ).rejects.toThrow();
        await expect(
          asUser(eve, 'select public.set_account_ban($1,true,$2,$3)', [
            bob,
            'Tentativo duplicato non consentito.',
            duration,
          ]),
        ).rejects.toThrow('già aggiornato');
        if (interval) {
          const [audit] = (
            await db.query<{ matches: boolean }>(
              `select ban_expires_at=((created_at at time zone 'UTC')+$2::interval) at time zone 'UTC' as matches from public.moderation_audit where target_id=$1 and action='account_suspended' order by created_at desc limit 1`,
              [bob, interval],
            )
          ).rows;
          expect(audit.matches).toBe(true);
          // Move only the expiry in the test fixture: no cleanup job or fresh JWT required.
          await db.query(
            "update public.profiles set banned_until=now()-interval '1 second' where id=$1",
            [bob],
          );
          expect(
            await asUser(bob, 'select * from public.profiles where id=$1', [bob]),
          ).toHaveLength(1);
          expect(
            await asUser(alice, 'select * from public.profiles where id=$1', [bob]),
          ).toHaveLength(1);
          const [expired] = await asUser<{ disabled: boolean }>(
            eve,
            'select disabled from public.moderation_accounts() where id=$1',
            [bob],
          );
          expect(expired.disabled).toBe(false);
        } else {
          await asUser(eve, 'select public.set_account_disabled($1,false,$2)', [
            bob,
            'Revoca anticipata verificata.',
          ]);
          expect(
            await asUser(bob, 'select * from public.profiles where id=$1', [bob]),
          ).toHaveLength(1);
        }
      }
      // Early revocation also clears a temporary ban using the legacy client RPC.
      await asUser(eve, 'select public.set_account_ban($1,true,$2,$3)', [
        bob,
        'Violazione verificata delle regole.',
        '3_days',
      ]);
      await asUser(eve, 'select public.set_account_disabled($1,false,$2)', [
        bob,
        'Revoca anticipata verificata.',
      ]);
      expect(
        (await db.query('select banned_until from public.profiles where id=$1', [bob])).rows,
      ).toEqual([{ banned_until: null }]);
    } finally {
      await db.query('update public.profiles set disabled=false,banned_until=null where id=$1', [
        bob,
      ]);
      await db.query('delete from private.admins where user_id=$1', [eve]);
    }
  });
  it('richiede MFA verificata anche nelle RPC dirette e lascia disponibile il profilo per il challenge', async () => {
    await db.query('insert into private.admins(user_id) values($1)', [eve]);
    try {
      await db.query("insert into auth.mfa_factors(user_id,status) values($1,'unverified')", [eve]);
      await db.query('select set_config(\'request.jwt.claims\',\'{"aal":"aal1"}\',false)');
      expect(await asUser(eve, 'select private.member() as allowed')).toEqual([{ allowed: true }]);
      await asUser(
        eve,
        'insert into public.mention_preferences(user_id) values($1) on conflict do nothing',
        [eve],
      );
      await db.query("update auth.mfa_factors set status='verified' where user_id=$1", [eve]);
      expect(await asUser(eve, 'select private.member() as allowed')).toEqual([{ allowed: false }]);
      expect(await asUser(eve, 'select private.admin() as allowed')).toEqual([{ allowed: false }]);
      await expect(asUser(eve, 'select * from public.moderation_accounts()')).rejects.toThrow(
        'Accesso negato',
      );
      await expect(
        asUser(eve, 'select public.set_account_ban($1,true,$2,$3)', [
          bob,
          'Tentativo senza secondo fattore.',
          '3_days',
        ]),
      ).rejects.toThrow('Accesso negato');
      expect(await asUser(eve, 'select * from public.posts')).toHaveLength(0);
      // MFA endpoints need the caller's own active profile before obtaining aal2.
      expect(await asUser(eve, 'select id from public.profiles')).toEqual([{ id: eve }]);
      expect(await asUser(eve, 'select * from public.my_sessions()')).toHaveLength(0);
      expect(await asUser(eve, 'select * from public.mention_preferences')).toHaveLength(0);
      await expect(
        asUser(
          eve,
          'update public.mention_preferences set mentions_enabled=false where user_id=$1 returning user_id',
          [eve],
        ),
      ).resolves.toHaveLength(0);
      await expect(
        asUser(eve, 'select public.revoke_my_session($1)', [crypto.randomUUID()]),
      ).rejects.toThrow('Accesso negato');
      await expect(
        asUser(eve, "update public.profiles set bio='Non consentito' where id=$1 returning id", [
          eve,
        ]),
      ).resolves.toHaveLength(0);
      await db.query('select set_config(\'request.jwt.claims\',\'{"aal":"aal2"}\',false)');
      expect(await asUser(eve, 'select private.member() as allowed')).toEqual([{ allowed: true }]);
      expect(await asUser(eve, 'select * from public.moderation_accounts()')).toHaveLength(3);
      // Accounts without verified factors continue using password-only sessions.
      await db.query("select set_config('request.jwt.claims','{}',false)");
      expect(await asUser(eve, 'select private.member() as allowed')).toEqual([{ allowed: false }]);
      expect(await asUser(bob, 'select private.member() as allowed')).toEqual([{ allowed: true }]);
    } finally {
      await db.query("select set_config('request.jwt.claims','{}',false)");
      await db.query('delete from auth.mfa_factors where user_id=$1', [eve]);
      await db.query('delete from public.mention_preferences where user_id=$1', [eve]);
      await db.query('delete from private.admins where user_id=$1', [eve]);
    }
  });
  it('i salvati sono privati anche per moderatori e non autorizzano post privati', async () => {
    const [{ id }] = await asUser<{ id: string }>(
      alice,
      'select id from public.posts where author_id=$1 limit 1',
      [alice],
    );
    const before = await asUser(alice, 'select * from public.notifications');
    await asUser(
      bob,
      'insert into public.bookmarks(user_id,post_id) values($1,$2) on conflict do nothing',
      [bob, id],
    );
    await asUser(
      bob,
      'insert into public.bookmarks(user_id,post_id) values($1,$2) on conflict do nothing',
      [bob, id],
    );
    expect(await asUser(bob, 'select * from public.bookmarks')).toHaveLength(1);
    expect(await asUser(alice, 'select * from public.bookmarks')).toHaveLength(0);
    expect(await asUser(alice, 'select * from public.notifications')).toEqual(before);
    await db.query('insert into private.admins(user_id) values($1)', [eve]);
    try {
      expect(await asUser(eve, 'select * from public.bookmarks')).toHaveLength(0);
      await expect(
        asUser(eve, 'insert into public.bookmarks(user_id,post_id) values($1,$2)', [eve, id]),
      ).rejects.toThrow('row-level security');
      await expect(
        asUser(alice, 'insert into public.bookmarks(user_id,post_id) values($1,$2)', [bob, id]),
      ).rejects.toThrow('row-level security');
      expect(await asUser(eve, 'delete from public.bookmarks returning post_id')).toHaveLength(0);
      await expect(asUser(bob, 'update public.bookmarks set user_id=$1', [eve])).rejects.toThrow(
        'permission denied',
      );
      await db.exec('set role anon');
      try {
        await expect(db.query('select * from public.bookmarks')).rejects.toThrow(
          'permission denied',
        );
      } finally {
        await db.exec('reset role');
      }
    } finally {
      await db.query('delete from private.admins where user_id=$1', [eve]);
    }
  });
  it('gli avvisi sono persistenti, limitati e non cambiano la privacy', async () => {
    await asUser(
      alice,
      "insert into public.posts(author_id,body,content_warning) values($1,'Finale del film','Spoiler')",
      [alice],
    );
    const rows = await asUser<{ id: string; content_warning: string }>(
      alice,
      "select id,content_warning from public.posts where body='Finale del film'",
    );
    expect(rows[0].content_warning).toBe('Spoiler');
    expect(await asUser(eve, 'select * from public.posts where id=$1', [rows[0].id])).toHaveLength(
      0,
    );
    await expect(
      asUser(alice, 'insert into public.posts(author_id,body,content_warning) values($1,$2,$3)', [
        alice,
        'Test',
        'x'.repeat(161),
      ]),
    ).rejects.toThrow('check constraint');
    await asUser(alice, 'insert into public.bookmarks(user_id,post_id) values($1,$2)', [
      alice,
      rows[0].id,
    ]);
    await asUser(alice, 'delete from public.posts where id=$1', [rows[0].id]);
    expect(
      (await db.query('select * from public.bookmarks where post_id=$1', [rows[0].id])).rows,
    ).toHaveLength(0);
  });
  it('non salva storie e contenuti scaduti e conserva un ordine stabile a parità di data', async () => {
    const ids = [crypto.randomUUID(), crypto.randomUUID(), crypto.randomUUID()].sort().reverse();
    // Fixtures created by SQL owner; insert guards require authenticated author identity.
    await db.exec(`select set_config('request.jwt.claim.sub','${alice}',false)`);
    for (const id of ids) {
      await db.query("insert into public.posts(id,author_id,body) values($1,$2,'Archivio')", [
        id,
        alice,
      ]);
      await asUser(alice, 'insert into public.bookmarks(user_id,post_id) values($1,$2)', [
        alice,
        id,
      ]);
    }
    await db.query(
      "update public.bookmarks set created_at='2026-01-01' where post_id=any($1::uuid[])",
      [ids],
    );
    const first = await asUser<{ post_id: string }>(
      alice,
      'select post_id from public.bookmarks where post_id=any($1::uuid[]) order by created_at desc,post_id desc limit 2',
      [ids],
    );
    const next = await asUser<{ post_id: string }>(
      alice,
      "select post_id from public.bookmarks where post_id=any($1::uuid[]) and (created_at,post_id)<('2026-01-01'::timestamptz,$2::uuid) order by created_at desc,post_id desc",
      [ids, first[1].post_id],
    );
    expect([...first, ...next].map((row) => row.post_id)).toEqual(ids);
    await db.query("update public.posts set expires_at=now()-interval '1 second' where id=$1", [
      ids[0],
    ]);
    expect(
      await asUser(alice, 'select * from public.bookmarks where post_id=$1', [ids[0]]),
    ).toHaveLength(0);
    await expect(
      asUser(
        alice,
        'insert into public.bookmarks(user_id,post_id) values($1,$2) on conflict do nothing',
        [alice, ids[0]],
      ),
    ).rejects.toThrow('row-level security');
    await asUser(alice, 'delete from public.bookmarks where post_id=$1', [ids[1]]);
    const path = `${alice}/${crypto.randomUUID()}`;
    await asUser(
      alice,
      'insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,10,$3)',
      [path, alice, 'image/png'],
    );
    await db.query("update public.posts set kind='story',media_path=$2 where id=$1", [
      ids[1],
      path,
    ]);
    await expect(
      asUser(alice, 'insert into public.bookmarks(user_id,post_id) values($1,$2)', [alice, ids[1]]),
    ).rejects.toThrow('row-level security');
    await db.query('delete from public.posts where id=any($1::uuid[])', [ids]);
  });

  it('mantiene i messaggi ordinari e applica la modalità solo ai nuovi invii', async () => {
    const id = await send(bob, alice, 0);
    await asUser(alice, 'select public.set_chat_settings($1,true,3600)', [bob]);
    const rows = await asUser<{ expires_at: string | null }>(
      alice,
      'select expires_at from public.messages where id=$1',
      [id],
    );
    expect(rows[0].expires_at).toBeNull();
    expect(await asUser(eve, 'select * from public.chat_settings')).toHaveLength(0);
    await expect(
      asUser(eve, 'select public.set_chat_settings($1,true,3600)', [bob]),
    ).rejects.toThrow('Accesso negato');
  });
  it('modifica atomica: revisione, ricevute obsolete, lettura e limite di 30 minuti', async () => {
    const id = await send(bob, alice, 0);
    const context = {
      id,
      sender_id: bob,
      recipient_id: alice,
      expires_at: null,
      retention: 'synced' as const,
      revision: 1,
    };
    const packet = await seal(devices[bob], [devices[bob], devices[alice]], context, 'Corretto');
    await asUser(bob, 'select public.edit_chat_message($1,$2,null)', [id, packet.sealed]);
    await asUser(alice, 'select public.chat_receipt($1,0,true)', [id]);
    const state = async () =>
      (
        await asUser<{ revision: number; read_at: string | null }>(
          bob,
          'select revision,read_at from public.message_states where id=$1',
          [id],
        )
      )[0];
    expect(await state()).toMatchObject({ revision: 1, read_at: null });
    await expect(asUser(bob, 'select public.chat_receipt($1,1,true)', [id])).rejects.toThrow(
      'Accesso negato',
    );
    await asUser(alice, 'select public.chat_receipt($1,1,true)', [id]);
    expect((await state()).read_at).not.toBeNull();
    const next = await seal(
      devices[bob],
      [devices[bob], devices[alice]],
      { ...context, revision: 2 },
      'Troppo tardi',
    );
    await expect(
      asUser(bob, 'select public.edit_chat_message($1,$2,null)', [id, next.sealed]),
    ).rejects.toThrow();
    const old = await send(bob, alice, 0);
    await db.query(
      "update public.message_states set created_at=now()-interval '31 minutes' where id=$1",
      [old],
    );
    const expired = await seal(
      devices[bob],
      [devices[bob], devices[alice]],
      { ...context, id: old },
      'Tardi',
    );
    await expect(
      asUser(bob, 'select public.edit_chat_message($1,$2,null)', [old, expired.sealed]),
    ).rejects.toThrow();
  });
  it('separa eliminazione personale e globale, senza permettere a terzi di agire', async () => {
    const id = await send(bob, alice, 0);
    await asUser(alice, 'select public.delete_chat_message($1,false)', [id]);
    expect(
      await asUser(alice, 'select * from public.hidden_messages where message_id=$1', [id]),
    ).toHaveLength(1);
    expect(
      await asUser(bob, 'select * from public.hidden_messages where message_id=$1', [id]),
    ).toHaveLength(0);
    expect(await asUser(bob, 'select * from public.messages where id=$1', [id])).toHaveLength(1);
    await expect(asUser(alice, 'select public.delete_chat_message($1,true)', [id])).rejects.toThrow(
      'Accesso negato',
    );
    await expect(asUser(eve, 'select public.delete_chat_message($1,false)', [id])).rejects.toThrow(
      'Accesso negato',
    );
    await asUser(bob, 'select public.delete_chat_message($1,true)', [id]);
    expect(await asUser(alice, 'select * from public.messages where id=$1', [id])).toHaveLength(0);
    const rows = await asUser<{ deleted_at: string | null }>(
      alice,
      'select deleted_at from public.message_states where id=$1',
      [id],
    );
    expect(rows[0].deleted_at).not.toBeNull();
  });
  it('conserva la revisione dopo consegna solo dispositivo e impedisce la resurrezione con retry', async () => {
    const id = await send(bob, alice, 0, null, 'device');
    const [{ encrypted }] = await asUser<{ encrypted: Record<string, unknown> }>(
      bob,
      'select encrypted from public.messages where id=$1',
      [id],
    );
    await asUser(alice, 'select public.acknowledge_chat_revision($1,0)', [id]);
    await asUser(
      bob,
      "insert into public.messages(id,sender_id,recipient_id,body,ttl_seconds,encrypted) values($1,$2,$3,'',0,$4) on conflict do nothing",
      [id, bob, alice, encrypted],
    );
    expect(await asUser(alice, 'select * from public.messages where id=$1', [id])).toHaveLength(0);
    const packet = await seal(
      devices[bob],
      [devices[bob], devices[alice]],
      {
        id,
        sender_id: bob,
        recipient_id: alice,
        expires_at: null,
        retention: 'device',
        revision: 1,
      },
      'Nuova revisione',
    );
    await asUser(bob, 'select public.edit_chat_message($1,$2,null)', [id, packet.sealed]);
    await asUser(alice, 'select public.acknowledge_chat_revision($1,0)', [id]);
    expect(await asUser(alice, 'select * from public.messages where id=$1', [id])).toHaveLength(1);
    await asUser(alice, 'select public.acknowledge_chat_revision($1,1)', [id]);
    expect(await asUser(alice, 'select * from public.messages where id=$1', [id])).toHaveLength(0);
  });
  it('protegge la scoperta e calcola metriche aggregate senza identificativi', async () => {
    await asUser(
      alice,
      "insert into public.explore_preferences(user_id,section,hidden) values($1,'contacts',true)",
      [alice],
    );
    expect(
      await asUser(alice, "select hidden from public.explore_preferences where section='contacts'"),
    ).toEqual([{ hidden: true }]);
    expect(await asUser(bob, 'select * from public.explore_preferences')).toHaveLength(0);
    await expect(
      asUser(
        alice,
        "insert into public.explore_preferences(user_id,section) values($1,'contacts')",
        [bob],
      ),
    ).rejects.toThrow(/row-level security|permission denied/);
    const columns = await db.query<{ column_name: string }>(
      "select column_name from information_schema.columns where table_name='product_metrics_daily'",
    );
    expect(columns.rows.map((row) => row.column_name)).not.toContain('user_id');
    await expect(asUser(alice, 'select public.refresh_product_metrics()')).rejects.toThrow(
      'permission denied',
    );
    await db.exec('set role service_role');
    try {
      await db.query('select public.refresh_product_metrics()');
    } finally {
      await db.exec('reset role');
    }
    expect(await asUser(alice, 'select * from public.product_metrics_daily')).toHaveLength(0);
    await db.query('insert into private.admins(user_id) values($1) on conflict do nothing', [eve]);
    try {
      expect(
        await asUser(
          eve,
          "select metric,count from public.product_metrics_daily where metric='onboarded_completed'",
        ),
      ).toHaveLength(1);
    } finally {
      await db.query('delete from private.admins where user_id=$1', [eve]);
    }
  });
  it('tiene private le reazioni e limita risposte, menzioni e condivisioni', async () => {
    await asUser(alice, "insert into public.posts(author_id,body) values($1,'Espressivo')", [
      alice,
    ]);
    const [{ id: postId }] = await asUser<{ id: string }>(
      alice,
      "select id from public.posts where author_id=$1 and body='Espressivo' order by created_at desc limit 1",
      [alice],
    );
    await asUser(
      alice,
      "insert into public.reactions(user_id,target_type,target_id,emoji) values($1,'post',$2,'❤️')",
      [alice, postId],
    );
    expect(
      await asUser(alice, 'select emoji from public.reactions where target_id=$1', [postId]),
    ).toEqual([{ emoji: '❤️' }]);
    // Il client usa UPSERT anche per cambiare emoji: richiede UPDATE e la relativa policy.
    await asUser(
      alice,
      "insert into public.reactions(user_id,target_type,target_id,emoji) values($1,'post',$2,'👍') on conflict(user_id,target_type,target_id) do update set user_id=excluded.user_id,target_type=excluded.target_type,target_id=excluded.target_id,emoji=excluded.emoji",
      [alice, postId],
    );
    expect(
      await asUser(alice, 'select emoji from public.reactions where target_id=$1', [postId]),
    ).toEqual([{ emoji: '👍' }]);
    expect(await asUser(bob, 'select * from public.reactions')).toHaveLength(0);
    await expect(
      asUser(
        eve,
        "insert into public.reactions(user_id,target_type,target_id,emoji) values($1,'post',$2,'👍')",
        [eve, postId],
      ),
    ).rejects.toThrow('row-level security');
    await expect(
      asUser(
        alice,
        "insert into public.reactions(user_id,target_type,target_id,emoji) values($1,'post',$2,'🔥')",
        [alice, postId],
      ),
    ).rejects.toThrow();

    await asUser(
      alice,
      "insert into public.comments(author_id,post_id,body,quote) values($1,$2,'Primo','')",
      [alice, postId],
    );
    const [{ id: parentId }] = await asUser<{ id: string }>(
      alice,
      'select id from public.comments where post_id=$1 order by created_at desc limit 1',
      [postId],
    );
    await asUser(
      alice,
      "insert into public.comments(author_id,post_id,body,parent_id,quote) values($1,$2,'Risposta',$3,'')",
      [alice, postId, parentId],
    );
    expect(
      await asUser<{ quote: string; parent_id: string }>(
        alice,
        'select quote,parent_id from public.comments where body=$1',
        ['Risposta'],
      ),
    ).toEqual([{ quote: 'Primo', parent_id: parentId }]);
    await asUser(bob, "insert into public.posts(author_id,body) values($1,'Altro post')", [bob]);
    const [{ id: otherPost }] = await asUser<{ id: string }>(
      bob,
      "select id from public.posts where author_id=$1 and body='Altro post' order by created_at desc limit 1",
      [bob],
    );
    await expect(
      asUser(
        alice,
        "insert into public.comments(author_id,post_id,body,parent_id) values($1,$2,'Fuori contesto',$3)",
        [alice, otherPost, parentId],
      ),
    ).rejects.toThrow('Risposta non disponibile');

    await asUser(alice, "insert into public.posts(author_id,body) values($1,'Ciao @bob')", [alice]);
    expect(
      await asUser<{ mentioned_id: string }>(
        bob,
        'select mentioned_id from public.mentions where mentioned_id=$1',
        [bob],
      ),
    ).toHaveLength(1);
    expect(
      await asUser<{ kind: string }>(
        bob,
        "select kind from public.notifications where kind='mention'",
      ),
    ).toHaveLength(1);
    await asUser(
      bob,
      'insert into public.mention_preferences(user_id,mentions_enabled) values($1,false) on conflict(user_id) do update set mentions_enabled=false',
      [bob],
    );
    const before = await asUser(bob, "select * from public.notifications where kind='mention'");
    await asUser(alice, "insert into public.posts(author_id,body) values($1,'Ancora @bob')", [
      alice,
    ]);
    expect(await asUser(bob, "select * from public.notifications where kind='mention'")).toEqual(
      before,
    );

    await asUser(
      alice,
      "insert into public.shares(user_id,target_type,target_id,destination_type,destination_id,note) values($1,'post',$2,'chat',$3,'Per te')",
      [alice, postId, bob],
    );
    expect(await asUser(alice, 'select note from public.shares')).toEqual([{ note: 'Per te' }]);
    expect(await asUser(bob, 'select note from public.shares')).toEqual([{ note: 'Per te' }]);
    await expect(
      asUser(
        alice,
        "insert into public.shares(user_id,target_type,target_id,destination_type,destination_id) values($1,'post',$2,'chat',$3)",
        [alice, postId, eve],
      ),
    ).rejects.toThrow('row-level security');
  });
  it('revoca le condivisioni in cerchia a invitati, estranei ed ex membri', async () => {
    const [{ create_circle: circleId }] = await asUser<{ create_circle: string }>(
      alice, "select public.create_circle('Condivisioni M3','Fixture',null)",
    );
    const [{ id: postId }] = await asUser<{ id: string }>(
      alice, "insert into public.posts(author_id,body) values($1,'Post di prova M3') returning id",
      [alice],
    );
    try {
      await asUser(alice, 'select public.invite_circle_member($1,$2)', [circleId, bob]);
      await asUser(alice,
        "insert into public.shares(user_id,target_type,target_id,destination_type,destination_id,note) values($1,'post',$2,'circle',$3,'Nota M3')",
        [alice, postId, circleId]);
      const readShares = (user: string) => asUser(
        user, "select note from public.shares where destination_type='circle' and destination_id=$1", [circleId],
      );
      expect(await readShares(alice)).toEqual([{ note: 'Nota M3' }]);
      expect(await readShares(eve)).toEqual([]);
      expect(await readShares(bob)).toEqual([]);
      await asUser(bob, 'select public.respond_circle_invite($1,true)', [circleId]);
      expect(await readShares(bob)).toEqual([{ note: 'Nota M3' }]);
      await asUser(alice, 'select public.remove_circle_member($1,$2)', [circleId, bob]);
      expect(await readShares(bob)).toEqual([]);
    } finally {
      await db.query("delete from public.shares where destination_type='circle' and destination_id=$1", [circleId]);
      await db.query('delete from public.posts where id=$1', [postId]);
      await asUser(alice, 'select public.delete_circle($1)', [circleId]);
    }
  });

  it('limita le collaborazioni ai contatti reciproci e blocca l’album dopo la chiusura', async () => {
    await asUser(alice, "insert into public.posts(author_id,body) values($1,'Collaboriamo')", [
      alice,
    ]);
    const created = await asUser<{ id: string }>(
      alice,
      "select id from public.posts where author_id=$1 and body='Collaboriamo' order by created_at desc limit 1",
      [alice],
    );
    const postId = created[0].id;
    await asUser(alice, 'select public.open_collaboration($1)', [postId]);
    await expect(
      asUser(alice, 'select public.invite_collaborator($1,$2)', [postId, eve]),
    ).rejects.toThrow('Invito non disponibile');
    await asUser(alice, 'select public.invite_collaborator($1,$2)', [postId, bob]);
    expect(
      await asUser<{ status: string }>(
        bob,
        'select status from public.collaborators where post_id=$1 and user_id=$2',
        [postId, bob],
      ),
    ).toEqual([{ status: 'invited' }]);
    await expect(
      asUser(bob, 'select public.set_collaborator_permission($1,$2,false,false,false)', [
        postId,
        bob,
      ]),
    ).rejects.toThrow('Accesso negato');
    await asUser(bob, 'select public.respond_to_album_invitation($1,false)', [postId]);
    await asUser(alice, 'select public.invite_collaborator($1,$2)', [postId, bob]);
    await asUser(bob, 'select public.respond_to_album_invitation($1,true)', [postId]);
    await expect(
      asUser(bob, 'select public.set_album_media_permission($1,$2,false)', [postId, bob]),
    ).rejects.toThrow('Accesso negato');
    await asUser(alice, 'select public.set_collaborator_permission($1,$2,true,false,true)', [postId, bob]);
    await asUser(alice, 'select public.set_album_media_permission($1,$2,false)', [postId, bob]);
    expect(await asUser(alice,
      'select can_media,can_caption,can_update from public.collaborators where post_id=$1 and user_id=$2',
      [postId, bob],
    )).toEqual([{ can_media: false, can_caption: false, can_update: true }]);
    await asUser(alice, 'select public.set_album_media_permission($1,$2,true)', [postId, bob]);
    await expect(
      asUser(bob, 'select public.respond_to_album_invitation($1,false)', [postId]),
    ).rejects.toThrow('Invito non disponibile');

    const paths: Record<string, string> = {
      bob: `${bob}/${crypto.randomUUID()}`,
      bob2: `${bob}/${crypto.randomUUID()}`,
      eve: `${eve}/${crypto.randomUUID()}`,
    };
    for (const [owner, path] of [
      [bob, paths.bob],
      [bob, paths.bob2],
      [eve, paths.eve],
    ] as const) {
      await asUser(
        owner,
        "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,100,'image/webp')",
        [path, owner],
      );
      await db.query(
        `insert into storage.objects(bucket_id,name,metadata) values('media',$1,'{"size":100,"mimetype":"image/webp"}')`,
        [path],
      );
    }
    const item = await asUser<{ add_album_item: string }>(
      bob,
      'select public.add_album_item($1,$2,$3)',
      [postId, paths.bob, 'Alba'],
    );
    const itemId = item[0].add_album_item;
    expect(
      await asUser(bob, 'select caption from public.album_items where id=$1', [itemId]),
    ).toEqual([{ caption: 'Alba' }]);
    await asUser(alice, 'select public.set_album_media_permission($1,$2,false)', [postId, bob]);
    await expect(
      asUser(bob, 'select public.add_album_item($1,$2,$3)', [postId, paths.bob2, 'x']),
    ).rejects.toThrow('Accesso negato');
    await expect(
      asUser(eve, 'select public.add_album_item($1,$2,$3)', [postId, paths.eve, 'x']),
    ).rejects.toThrow('Album non disponibile');
    await expect(
      asUser(bob, 'insert into public.album_items(post_id,media_path,added_by) values($1,$2,$3)', [
        postId,
        paths.bob2,
        bob,
      ]),
    ).rejects.toThrow('permission denied');
    await expect(asUser(eve, 'select public.remove_album_item($1)', [itemId])).rejects.toThrow(
      'Accesso negato',
    );

    await expect(asUser(bob, 'select public.close_album($1)', [postId])).rejects.toThrow(
      'Accesso negato',
    );
    await asUser(alice, 'select public.close_album($1)', [postId]);
    await expect(
      asUser(bob, 'select public.add_album_item($1,$2,$3)', [postId, paths.bob2, 'x']),
    ).rejects.toThrow('Album non disponibile');
    await asUser(alice, 'select public.remove_album_item($1)', [itemId]);
    expect(
      await asUser(alice, 'select * from public.album_items where post_id=$1', [postId]),
    ).toHaveLength(0);
  });
  it('genera il digest nel rispetto di privacy, blocchi e idempotenza del periodo', async () => {
    await expect(
      asUser(alice, 'insert into public.digest_preferences(user_id,enabled) values($1,true)', [
        bob,
      ]),
    ).rejects.toThrow(/row-level security|permission denied/);
    await expect(
      asUser(
        eve,
        "insert into public.digest_preferences(user_id,enabled,channel) values($1,true,'email')",
        [eve],
      ),
    ).rejects.toThrow();
    await asUser(
      alice,
      "insert into public.digest_preferences(user_id,enabled,frequency,channel,email_consent,email_consent_at) values($1,true,'daily','in_app',false,null)",
      [alice],
    );
    expect(await asUser(bob, 'select * from public.digest_preferences')).toHaveLength(0);

    await asUser(
      bob,
      "insert into public.posts(author_id,body) values($1,'#cucina pasta al limone')",
      [bob],
    );
    await asUser(
      eve,
      "insert into public.posts(author_id,body) values($1,'#cucina segreto di eve')",
      [eve],
    );
    await asUser(
      alice,
      'insert into public.blocks(blocker_id,blocked_id) values($1,$2) on conflict do nothing',
      [alice, eve],
    );
    await asUser(
      alice,
      "insert into public.digest_sources(user_id,source_type,source_id) values($1,'person',$2),($1,'person',$3),($1,'topic','cucina')",
      [alice, bob, eve],
    );

    const circle = await asUser<{ create_circle: string }>(
      alice,
      "select public.create_circle('Digest','Solo per il digest',null)",
    );
    const circleId = circle[0].create_circle;
    await asUser(
      alice,
      "select public.create_circle_post(array[$1]::uuid[],'Novità della cerchia','',null,'')",
      [circleId],
    );
    await asUser(
      alice,
      "insert into public.digest_sources(user_id,source_type,source_id) values($1,'circle',$2)",
      [alice, circleId],
    );

    const generated = await asUser<{ digest_refresh: { post_id: string; reason: string }[] }>(
      alice,
      'select public.digest_refresh()',
    );
    const items = generated[0].digest_refresh;
    expect(items.length).toBeGreaterThan(0);
    expect(items.length).toBeLessThanOrEqual(5);
    expect(items.map((item) => item.reason).some((reason) => reason.startsWith('Cerchia'))).toBe(
      true,
    );
    const evePost = await db.query<{ id: string }>(
      "select id from public.posts where author_id=$1 and body like '%segreto di eve%'",
      [eve],
    );
    expect(items.map((item) => item.post_id)).not.toContain(evePost.rows[0].id);

    await asUser(alice, 'select public.digest_refresh()');
    expect(
      await asUser(alice, 'select period_key from public.digest_deliveries where user_id=$1', [
        alice,
      ]),
    ).toHaveLength(1);
    expect(await asUser(bob, 'select * from public.digest_deliveries')).toHaveLength(0);
    await expect(
      asUser(
        alice,
        "insert into public.digest_deliveries(user_id,period_key,items) values($1,'x','[]')",
        [alice],
      ),
    ).rejects.toThrow('permission denied');
  });
  it('un blocco revoca visibilità e follow in entrambe le direzioni', async () => {
    await asUser(alice, 'insert into public.blocks(blocker_id,blocked_id) values($1,$2)', [
      alice,
      bob,
    ]);
    expect(
      await asUser(bob, 'select * from public.posts where author_id=$1', [alice]),
    ).toHaveLength(0);
    expect(await asUser(bob, 'select * from public.follows')).toHaveLength(0);
    expect(await asUser(bob, 'select * from public.bookmarks')).toHaveLength(0);
    await expect(
      asUser(
        bob,
        "insert into public.messages(sender_id,recipient_id,body) values($1,$2,'Ancora qui')",
        [bob, alice],
      ),
    ).rejects.toThrow('Accesso negato');
  });
  it('restituisce la chiave di un post appena inserito dall’autore', async () => {
    const mediaPath = `${alice}/${crypto.randomUUID()}`;
    await asUser(
      alice,
      "insert into public.media_assets(path,owner_id,bytes,mime) values($1,$2,100,'image/webp')",
      [mediaPath, alice],
    );
    await db.query(
      "insert into storage.objects(bucket_id,name,metadata) values('media',$1,'{}')",
      [mediaPath],
    );
    const created = await asUser<{ activity_key: string }>(
      alice,
      "insert into public.posts(author_id,body,kind,media_path,alt,content_warning) values($1,'Pubblicazione','post',$2,'Immagine','') returning activity_key",
      [alice, mediaPath],
    );
    expect(created).toHaveLength(1);
    expect(created[0].activity_key).toMatch(/^[0-9a-f-]{36}$/);
    expect(
      await asUser(bob, "select id from public.posts where body='Pubblicazione'"),
    ).toHaveLength(0);
  });
  it('disabilitando un account nega accesso anche a un token già emesso', async () => {
    await db.query('update public.profiles set disabled=true where id=$1', [bob]);
    expect(await asUser(bob, 'select * from public.messages')).toHaveLength(0);
    expect(await asUser(bob, 'select * from public.profiles')).toHaveLength(0);
  });
  it('la soglia account vale anche per chiamate dirette ad Auth', async () => {
    await db.exec('update private.settings set max_members=3');
    await invite('last@example.test', 'valid-token-long');
    await expect(
      signup(
        '00000000-0000-4000-8000-000000000010',
        'last@example.test',
        'last',
        'valid-token-long',
      ),
    ).rejects.toThrow('Registrazioni chiuse');
  });
  it('visited profile metadata and post archive enforce private, approved, revoked and blocked access', async () => {
    await db.exec('update private.settings set max_members=20');
    const author = '00000000-0000-4000-8000-000000000011';
    const reader = '00000000-0000-4000-8000-000000000012';
    for (const [id, name] of [
      [author, 'personauthor'],
      [reader, 'personreader'],
    ]) {
      const email = `${name}@example.test`;
      const token = `invite-person-${name}`;
      await invite(email, token);
      await signup(id, email, name, token);
    }
    await asUser(
      author,
      "insert into public.posts(author_id,body,kind) values($1,'Archivio sintetico','post')",
      [author],
    );
    const metadata = () =>
      asUser(
        reader,
        'select id,username,display_name,bio,is_private from public.profiles where id=$1',
        [author],
      );
    const archive = () =>
      asUser(
        reader,
        "select id from public.posts where author_id=$1 and kind='post' order by created_at desc,id desc limit 41",
        [author],
      );
    expect(await metadata()).toHaveLength(1);
    expect(await archive()).toHaveLength(0);
    await asUser(reader, 'insert into public.follows(follower_id,following_id) values($1,$2)', [
      reader,
      author,
    ]);
    expect(await archive()).toHaveLength(0);
    await asUser(
      author,
      'update public.follows set accepted=true where follower_id=$1 and following_id=$2',
      [reader, author],
    );
    expect(await archive()).toHaveLength(1);
    await asUser(reader, 'delete from public.follows where follower_id=$1 and following_id=$2', [
      reader,
      author,
    ]);
    expect(await archive()).toHaveLength(0);
    await asUser(author, 'update public.profiles set is_private=false where id=$1', [author]);
    expect(await archive()).toHaveLength(1);
    await asUser(author, 'insert into public.blocks(blocker_id,blocked_id) values($1,$2)', [
      author,
      reader,
    ]);
    expect(await metadata()).toHaveLength(0);
    expect(await archive()).toHaveLength(0);
  });
  it('explicit relationship writes preserve ownership, idempotency and immediate block revocation', async () => {
    const owner = '00000000-0000-4000-8000-000000000013';
    const reader = '00000000-0000-4000-8000-000000000014';
    const outsider = '00000000-0000-4000-8000-000000000015';
    for (const [id, name] of [[owner, 'relowner'], [reader, 'relreader'], [outsider, 'reloutsider']]) {
      const email = `${name}@example.test`, token = `invite-relationship-${name}`;
      await invite(email, token); await signup(id, email, name, token);
    }
    const follow = () => asUser(reader, 'insert into public.follows(follower_id,following_id) values($1,$2) on conflict(follower_id,following_id) do nothing', [reader, owner]);
    await follow(); await follow();
    const pair = () => asUser<{ accepted: boolean }>(reader, 'select accepted from public.follows where follower_id=$1 and following_id=$2', [reader, owner]);
    expect(await pair()).toEqual([{ accepted: false }]);
    expect(await asUser(outsider, 'select * from public.follows where following_id=$1', [owner])).toHaveLength(0);
    await asUser(outsider, 'update public.follows set accepted=true where follower_id=$1 and following_id=$2', [reader, owner]);
    expect(await pair()).toEqual([{ accepted: false }]);
    await asUser(owner, 'update public.follows set accepted=true where follower_id=$1 and following_id=$2 and accepted=false', [reader, owner]);
    await follow();
    expect(await pair()).toEqual([{ accepted: true }]);
    await asUser(owner, 'delete from public.follows where follower_id=$1 and following_id=$2 and accepted=false', [reader, owner]);
    expect(await pair()).toEqual([{ accepted: true }]);
    await asUser(owner, "insert into public.posts(author_id,body,kind) values($1,'Relazione privata','post')", [owner]);
    expect(await asUser(reader, 'select id from public.posts where author_id=$1', [owner])).toHaveLength(1);
    await asUser(owner, 'insert into public.follows(follower_id,following_id) values($1,$2)', [owner, reader]);
    const block = () => asUser(reader, 'insert into public.blocks(blocker_id,blocked_id) values($1,$2) on conflict(blocker_id,blocked_id) do nothing', [reader, owner]);
    await block(); await block();
    expect(await pair()).toHaveLength(0);
    expect(await asUser(owner, 'select * from public.follows where follower_id=$1', [owner])).toHaveLength(0);
    expect(await asUser(reader, 'select id from public.posts where author_id=$1', [owner])).toHaveLength(0);
    expect(await asUser(reader, 'select id from public.profiles where id=$1', [owner])).toHaveLength(0);
    expect(await asUser(reader, 'select blocked_id from public.blocks where blocker_id=$1', [reader])).toHaveLength(1);
    expect(await asUser(outsider, 'select * from public.blocks where blocker_id=$1', [reader])).toHaveLength(0);
    await asUser(reader, 'delete from public.blocks where blocker_id=$1 and blocked_id=$2', [reader, owner]);
    expect(await pair()).toHaveLength(0);
    expect(await asUser(reader, 'select id from public.profiles where id=$1', [owner])).toHaveLength(1);
    expect(await asUser(reader, 'select id from public.posts where author_id=$1', [owner])).toHaveLength(0);
  });

});
