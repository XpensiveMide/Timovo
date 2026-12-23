-- Private parcel evidence storage and chain-of-custody metadata.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('parcel-delivery-evidence','parcel-delivery-evidence',false,5242880,array['image/jpeg','image/png','image/webp','image/heic'])
on conflict(id) do update set public=false,file_size_limit=5242880,allowed_mime_types=excluded.allowed_mime_types;

create table if not exists public.parcel_delivery_evidence (
 id uuid primary key default gen_random_uuid(),
 booking_id uuid not null references public.bookings(id) on delete restrict,
 uploaded_by uuid not null references auth.users(id) on delete restrict,
 evidence_type text not null check(evidence_type in ('parcel_pickup','parcel_condition','recipient_handover')),
 object_path text not null unique,
 mime_type text not null check(mime_type in ('image/jpeg','image/png','image/webp','image/heic')),
 file_size_bytes integer not null check(file_size_bytes between 1 and 5242880),
 sha256_hex text not null check(sha256_hex ~ '^[a-f0-9]{64}$'),
 created_at timestamptz not null default now(),
 constraint parcel_evidence_path_matches_owner check(object_path like booking_id::text||'/'||uploaded_by::text||'/%')
);
create index if not exists parcel_delivery_evidence_booking_created_idx on public.parcel_delivery_evidence(booking_id,created_at desc);
alter table public.parcel_delivery_evidence enable row level security;
revoke all on public.parcel_delivery_evidence from public,anon;
grant select,insert on public.parcel_delivery_evidence to authenticated;

drop policy if exists parcel_evidence_participants_read on public.parcel_delivery_evidence;
create policy parcel_evidence_participants_read on public.parcel_delivery_evidence for select to authenticated
using (
 private.timovo_session_is_active()
 and exists(select 1 from public.bookings b where b.id=booking_id and (b.customer_id=auth.uid() or b.driver_id=auth.uid()))
);
drop policy if exists parcel_evidence_assigned_driver_insert on public.parcel_delivery_evidence;
create policy parcel_evidence_assigned_driver_insert on public.parcel_delivery_evidence for insert to authenticated
with check (
 private.timovo_session_is_active()
 and uploaded_by=auth.uid()
 and exists(select 1 from public.bookings b where b.id=booking_id and b.driver_id=auth.uid() and b.service_type='express' and b.status in ('accepted','arrived','in_progress'))
 and exists(select 1 from storage.objects o where o.bucket_id='parcel-delivery-evidence' and o.name=object_path and o.owner_id=auth.uid()::text)
 and not exists(select 1 from public.admin_users a where a.user_id=auth.uid())
);

drop policy if exists parcel_evidence_storage_driver_upload on storage.objects;
create policy parcel_evidence_storage_driver_upload on storage.objects for insert to authenticated
with check (
 bucket_id='parcel-delivery-evidence'
 and private.timovo_session_is_active()
 and split_part(name,'/',2)=auth.uid()::text
 and exists(select 1 from public.drivers d where d.id=auth.uid())
 and not exists(select 1 from public.admin_users a where a.user_id=auth.uid())
 and exists(select 1 from public.bookings b where b.id::text=split_part(name,'/',1) and b.driver_id=auth.uid() and b.service_type='express' and b.status in ('accepted','arrived','in_progress'))
);
drop policy if exists parcel_evidence_storage_participant_read on storage.objects;
create policy parcel_evidence_storage_participant_read on storage.objects for select to authenticated
using (
 bucket_id='parcel-delivery-evidence'
 and private.timovo_session_is_active()
 and exists(select 1 from public.parcel_delivery_evidence e join public.bookings b on b.id=e.booking_id where e.object_path=storage.objects.name and (b.customer_id=auth.uid() or b.driver_id=auth.uid()))
);
drop policy if exists parcel_evidence_storage_admin_mfa_read on storage.objects;
create policy parcel_evidence_storage_admin_mfa_read on storage.objects for select to authenticated
using (
 bucket_id='parcel-delivery-evidence'
 and private.timovo_session_is_active()
 and coalesce(auth.jwt()->>'aal','aal1')='aal2'
 and exists(select 1 from public.admin_users a where a.user_id=auth.uid())
);

comment on table public.parcel_delivery_evidence is 'Private parcel chain-of-custody evidence metadata. Files remain in the private parcel-delivery-evidence bucket; SHA-256 is recorded for integrity checks.';
