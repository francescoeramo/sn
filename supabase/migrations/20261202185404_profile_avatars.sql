create table public.profile_avatars (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  jpeg bytea not null check (
    octet_length(jpeg) between 5 and 65536
    and substring(jpeg from 1 for 3) = decode('ffd8ff', 'hex')
    and substring(jpeg from octet_length(jpeg)-1 for 2) = decode('ffd9', 'hex')
  )
);

alter table public.profile_avatars enable row level security;
revoke all on public.profile_avatars from public, anon, authenticated;
grant select, insert, update, delete on public.profile_avatars to authenticated;

create policy profile_avatars_read on public.profile_avatars for select to authenticated
using (exists (select 1 from public.profiles p where p.id = profile_id));

create policy profile_avatars_insert on public.profile_avatars for insert to authenticated
with check (private.member() and profile_id = (select auth.uid()));

create policy profile_avatars_update on public.profile_avatars for update to authenticated
using (private.member() and profile_id = (select auth.uid()))
with check (private.member() and profile_id = (select auth.uid()));

create policy profile_avatars_remove on public.profile_avatars for delete to authenticated
using (private.member() and profile_id = (select auth.uid()));
