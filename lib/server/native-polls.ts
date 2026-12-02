import { ApiError, checked, type identityFrom } from '@/lib/server/supabase';

type Identity = Awaited<ReturnType<typeof identityFrom>>;

type PollResult = {
  option_id: string;
  votes: number;
  selected: boolean;
};

export async function nativePoll({ db }: Identity, id: string) {
  const poll = checked(
    await db.from('polls').select('closes_at').eq('post_id', id).maybeSingle(),
  );
  if (!poll) throw new ApiError('Sondaggio non disponibile.', 404);

  const rows = checked(await db.rpc('poll_results', { target_polls: [id] })) as PollResult[];
  if (!rows.length) throw new ApiError('Sondaggio non disponibile.', 404);

  const closed = poll.closes_at !== null && Date.parse(poll.closes_at) <= Date.now();
  const selected = rows.find((row) => row.selected)?.option_id ?? null;
  return {
    closed,
    selected,
    results: closed || selected
      ? rows.map(({ option_id, votes }) => ({ option_id, votes }))
      : [],
  };
}
