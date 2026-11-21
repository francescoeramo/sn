-- Video uploads: 20 MB decimal; other attachments retain the 3 MiB limit.
-- Existing rows, RLS and aggregate user/global quotas remain valid.
alter table public.media_assets drop constraint media_assets_bytes_check;
alter table public.media_assets add constraint media_assets_bytes_check
  check (bytes between 1 and case when mime in ('video/mp4', 'video/webm')
    then 20000000 else 3145728 end);
update storage.buckets set file_size_limit = 20000000 where id = 'media';
