
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('trip-voice-notes', 'trip-voice-notes', false, 5242880,
  array['audio/webm','audio/mp4','audio/ogg','audio/mpeg','audio/wav','audio/x-wav'])
on conflict (id) do update set
  public = false,
  file_size_limit = 5242880,
  allowed_mime_types = excluded.allowed_mime_types;

create policy "Trip participants view voice notes"
on storage.objects for select to authenticated
using (
  bucket_id = 'trip-voice-notes'
  and exists (
    select 1 from public.bookings b
    where b.id::text = split_part(name, '/', 1)
      and (b.customer_id = (select auth.uid()) or b.driver_id = (select auth.uid()))
  )
);

create policy "Active trip participants upload own voice notes"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'trip-voice-notes'
  and split_part(name, '/', 2) = (select auth.uid())::text
  and exists (
    select 1 from public.bookings b
    where b.id::text = split_part(name, '/', 1)
      and (b.customer_id = (select auth.uid()) or b.driver_id = (select auth.uid()))
      and b.driver_id is not null
      and b.status = any (array['accepted','arrived','in_progress']::text[])
  )
);
