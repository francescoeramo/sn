-- Keep the existing identity checks while letting Postgres cache auth.uid() per statement.
alter policy post_media_add on public.post_media
  with check (
    owner_id = (select auth.uid())
    and exists (
      select 1 from public.posts p
      where p.id = post_id and p.author_id = (select auth.uid())
    )
    and exists (
      select 1 from public.media_assets a
      where a.path = media_path and a.owner_id = (select auth.uid()) and not a.deleting
    )
  );

-- Support foreign-key checks and cascades when profiles or poll options are removed.
create index if not exists post_media_owner_id_idx on public.post_media (owner_id);
create index if not exists poll_votes_user_id_idx on public.poll_votes (user_id);
create index if not exists poll_votes_poll_id_option_id_idx on public.poll_votes (poll_id, option_id);
