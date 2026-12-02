-- Respond only to pending invitations. Leaving an active collaboration uses remove_collaborator.
create function public.respond_to_album_invitation(target_post uuid, accept_invite boolean) returns void
language plpgsql security definer set search_path='' as $$
begin
  perform private.throttle('collaboration_manage',40);
  if accept_invite then
    update public.collaborators set status='active'
    where post_id=target_post and user_id=auth.uid() and status='invited'
      and private.can_see_post(target_post);
  else
    delete from public.collaborators
    where post_id=target_post and user_id=auth.uid() and status='invited';
  end if;
  if not found then raise exception 'Invito non disponibile'; end if;
end $$;

revoke all on function public.respond_to_album_invitation(uuid,boolean) from public,anon;
grant execute on function public.respond_to_album_invitation(uuid,boolean) to authenticated;

-- Update the media capability without overwriting flags managed by existing clients.
create function public.set_album_media_permission(target_post uuid, other uuid, allow_media boolean) returns void
language plpgsql security definer set search_path='' as $$
begin
  perform private.throttle('collaboration_manage',40);
  update public.collaborators set can_media=allow_media
  where post_id=target_post and user_id=other
    and exists(select 1 from public.collaborative_posts c
               where c.post_id=target_post and c.owner_id=auth.uid());
  if not found then raise exception 'Accesso negato'; end if;
end $$;

revoke all on function public.set_album_media_permission(uuid,uuid,boolean) from public,anon;
grant execute on function public.set_album_media_permission(uuid,uuid,boolean) to authenticated;
