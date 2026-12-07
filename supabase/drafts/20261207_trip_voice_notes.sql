-- DRAFT ONLY — do not apply to production until a verified database backup/restore path exists.
-- TIMOVO trip voice-note attachments. Keeps existing trip_messages unchanged.
--
-- Browser compatibility contract:
-- MediaRecorder may report values such as "audio/webm;codecs=opus" or
-- "audio/ogg;codecs=opus". Before inserting metadata or uploading, the client
-- must validate the actual recording format and map it to the canonical
-- container MIME below ("audio/webm" or "audio/ogg"). Pass that canonical
-- value as Supabase Storage upload option contentType and store the same value
-- in mime_type. Do not trust a client-supplied MIME string as proof of content.
-- Keep a matching file extension (.webm, .ogg, .m4a, .aac, .mp3, .wav).
-- Test actual output on iOS Safari and Android Chrome before enabling this.

begin;

create table if not exists public.trip_message_attachments (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete restrict,
  object_path text not null unique,
  mime_type text not null check (mime_type in (
    'audio/webm','audio/mp4','audio/aac','audio/ogg','audio/mpeg','audio/wav'
  )),
  duration_seconds integer not null check (duration_seconds between 1 and 120),
  created_at timestamptz not null default now(),
  constraint trip_message_attachments_path_matches_booking
    check (split_part(object_path, '/', 1) = booking_id::text)
);

create index if not exists trip_message_attachments_booking_created_idx
  on public.trip_message_attachments (booking_id, created_at);

alter table public.trip_message_attachments enable row level security;

-- New public tables are not automatically exposed to the Data API on newer
-- Supabase projects. Grant only the operations used by this client; RLS below
-- still restricts every row to the booking participants/sender.
grant select, insert, delete on table public.trip_message_attachments to authenticated;

create policy "trip_audio_participants_read"
on public.trip_message_attachments
for select
to authenticated
using (
  exists (
    select 1 from public.bookings b
    where b.id = booking_id
      and (b.customer_id = (select auth.uid()) or b.driver_id = (select auth.uid()))
  )
);

create policy "trip_audio_active_participants_insert"
on public.trip_message_attachments
for insert
to authenticated
with check (
  sender_id = (select auth.uid())
  and exists (
    select 1 from public.bookings b
    where b.id = booking_id
      and (b.customer_id = (select auth.uid()) or b.driver_id = (select auth.uid()))
      and b.driver_id is not null
      and b.status in ('accepted','arrived','in_progress')
  )
);

create policy "trip_audio_sender_delete"
on public.trip_message_attachments
for delete
to authenticated
using (sender_id = (select auth.uid()));

-- Private bucket. 10 MB cap; browser validation is not the security boundary.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'trip-audio',
  'trip-audio',
  false,
  10485760,
  array[
    'audio/webm','audio/mp4','audio/aac','audio/ogg','audio/mpeg','audio/wav'
  ]
)
on conflict (id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create policy "trip_audio_storage_participant_read"
on storage.objects
for select
to authenticated
using (
  bucket_id = 'trip-audio'
  and exists (
    select 1
    from public.trip_message_attachments a
    join public.bookings b on b.id = a.booking_id
    where a.object_path = name
      and (b.customer_id = (select auth.uid()) or b.driver_id = (select auth.uid()))
  )
);

create policy "trip_audio_storage_active_sender_upload"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'trip-audio'
  and exists (
    select 1
    from public.trip_message_attachments a
    join public.bookings b on b.id = a.booking_id
    where a.object_path = name
      and a.sender_id = (select auth.uid())
      and (b.customer_id = (select auth.uid()) or b.driver_id = (select auth.uid()))
      and b.driver_id is not null
      and b.status in ('accepted','arrived','in_progress')
  )
);

create policy "trip_audio_storage_sender_delete"
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'trip-audio'
  and exists (
    select 1
    from public.trip_message_attachments a
    where a.object_path = name
      and a.sender_id = (select auth.uid())
  )
);

commit;
