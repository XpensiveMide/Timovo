-- TIMOVO courier delivery foundation.
-- Separate from passenger rides. This migration creates private job/contact/PIN/proof
-- records only; booking UI, driver offers, pricing, notifications and live dispatch
-- remain separate integration work. No customer contact details are exposed publicly.

begin;

create table if not exists public.courier_jobs (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references auth.users(id) on delete restrict,
  assigned_driver_id uuid references auth.users(id) on delete restrict,
  status text not null default 'requested'
    check (status in (
      'requested','offered','accepted','assigned','pickup_arrived','picked_up',
      'in_transit','delivery_arrived','delivered','delivery_failed','returning',
      'returned','cancelled'
    )),
  parcel_category text not null
    check (parcel_category in ('documents','small_parcel','medium_parcel','large_parcel','fragile','food','other')),
  parcel_description text not null check (length(btrim(parcel_description)) between 3 and 500),
  quantity integer not null default 1 check (quantity between 1 and 100),
  weight_kg numeric(8,2) check (weight_kg is null or weight_kg between 0.01 and 5000),
  length_cm numeric(8,2) check (length_cm is null or length_cm between 1 and 2000),
  width_cm numeric(8,2) check (width_cm is null or width_cm between 1 and 2000),
  height_cm numeric(8,2) check (height_cm is null or height_cm between 1 and 2000),
  declared_value numeric(12,2) check (declared_value is null or declared_value >= 0),
  currency text not null default 'NGN' check (currency = 'NGN'),
  pickup_state text not null,
  pickup_city text not null,
  pickup_address text not null,
  pickup_instructions text check (pickup_instructions is null or length(pickup_instructions) <= 1000),
  pickup_latitude numeric(9,6) check (pickup_latitude is null or pickup_latitude between -90 and 90),
  pickup_longitude numeric(9,6) check (pickup_longitude is null or pickup_longitude between -180 and 180),
  recipient_name text not null check (length(btrim(recipient_name)) between 2 and 120),
  delivery_state text not null,
  delivery_city text not null,
  delivery_address text not null,
  delivery_instructions text check (delivery_instructions is null or length(delivery_instructions) <= 1000),
  delivery_latitude numeric(9,6) check (delivery_latitude is null or delivery_latitude between -90 and 90),
  delivery_longitude numeric(9,6) check (delivery_longitude is null or delivery_longitude between -180 and 180),
  quoted_fare numeric(12,2) check (quoted_fare is null or quoted_fare >= 0),
  agreed_fare numeric(12,2) check (agreed_fare is null or agreed_fare >= 0),
  driver_minimum_fare numeric(12,2) check (driver_minimum_fare is null or driver_minimum_fare >= 0),
  pickup_arrived_at timestamptz,
  picked_up_at timestamptz,
  delivered_at timestamptz,
  failed_at timestamptz,
  failure_reason text check (failure_reason is null or length(failure_reason) <= 1000),
  cancelled_at timestamptz,
  created_at timestamptz not null default pg_catalog.now(),
  updated_at timestamptz not null default pg_catalog.now(),
  check (agreed_fare is null or quoted_fare is null or agreed_fare <= 1000000000),
  check (driver_minimum_fare is null or agreed_fare is null or agreed_fare >= driver_minimum_fare)
);

create index if not exists courier_jobs_sender_created_idx
  on public.courier_jobs(sender_id, created_at desc);
create index if not exists courier_jobs_driver_status_idx
  on public.courier_jobs(assigned_driver_id, status, created_at desc);
create index if not exists courier_jobs_status_created_idx
  on public.courier_jobs(status, created_at desc);

alter table public.courier_jobs enable row level security;
revoke all on public.courier_jobs from public, anon, authenticated;
grant select on public.courier_jobs to authenticated;

drop policy if exists "Courier participants read their jobs" on public.courier_jobs;
create policy "Courier participants read their jobs"
on public.courier_jobs
for select
to authenticated
using (
  sender_id = (select auth.uid())
  or assigned_driver_id = (select auth.uid())
);

-- Sender/recipient phone numbers and any contact notes are deliberately isolated
-- from the job row. They must only be retrieved through a future permission-checked
-- server RPC at the appropriate delivery stage.
create table if not exists public.courier_job_contacts (
  job_id uuid primary key references public.courier_jobs(id) on delete cascade,
  sender_phone text not null check (length(btrim(sender_phone)) between 5 and 32),
  recipient_phone text not null check (length(btrim(recipient_phone)) between 5 and 32),
  sender_contact_note text check (sender_contact_note is null or length(sender_contact_note) <= 500),
  recipient_contact_note text check (recipient_contact_note is null or length(recipient_contact_note) <= 500),
  created_at timestamptz not null default pg_catalog.now(),
  updated_at timestamptz not null default pg_catalog.now()
);
alter table public.courier_job_contacts enable row level security;
revoke all on public.courier_job_contacts from public, anon, authenticated;

-- PIN hashes only: never store delivery PINs in plaintext or expose them to clients.
create table if not exists public.courier_delivery_secrets (
  job_id uuid primary key references public.courier_jobs(id) on delete cascade,
  pickup_pin_hash text,
  delivery_pin_hash text,
  pickup_pin_expires_at timestamptz,
  delivery_pin_expires_at timestamptz,
  pickup_verified_at timestamptz,
  delivery_verified_at timestamptz,
  pickup_attempt_count integer not null default 0 check (pickup_attempt_count between 0 and 20),
  delivery_attempt_count integer not null default 0 check (delivery_attempt_count between 0 and 20),
  locked_until timestamptz,
  updated_at timestamptz not null default pg_catalog.now()
);
alter table public.courier_delivery_secrets enable row level security;
revoke all on public.courier_delivery_secrets from public, anon, authenticated;

create table if not exists public.courier_job_events (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null references public.courier_jobs(id) on delete restrict,
  actor_id uuid references auth.users(id) on delete set null,
  event_type text not null check (event_type in (
    'created','offer_sent','offer_accepted','offer_declined','driver_assigned',
    'pickup_arrived','pickup_pin_verified','parcel_collected','in_transit',
    'delivery_arrived','delivery_pin_verified','proof_submitted','delivered',
    'delivery_failed','return_started','returned','cancelled','support_review'
  )),
  public_note text check (public_note is null or length(public_note) <= 500),
  created_at timestamptz not null default pg_catalog.now()
);
create index if not exists courier_job_events_job_created_idx
  on public.courier_job_events(job_id, created_at);
alter table public.courier_job_events enable row level security;
revoke all on public.courier_job_events from public, anon, authenticated;
grant select on public.courier_job_events to authenticated;

drop policy if exists "Courier participants read job events" on public.courier_job_events;
create policy "Courier participants read job events"
on public.courier_job_events
for select
to authenticated
using (
  exists (
    select 1 from public.courier_jobs j
    where j.id = courier_job_events.job_id
      and (j.sender_id = (select auth.uid()) or j.assigned_driver_id = (select auth.uid()))
  )
);

-- Proof metadata is private. Store only a private bucket object key, never a public URL.
-- Actual bucket provisioning, signed access and retention policy are separate launch gates.
create table if not exists public.courier_delivery_proofs (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null references public.courier_jobs(id) on delete restrict,
  submitted_by uuid not null references auth.users(id) on delete restrict,
  proof_type text not null check (proof_type in ('photo','signature','recipient_confirmation','exception_photo')),
  private_object_key text check (private_object_key is null or length(private_object_key) <= 500),
  recipient_name_confirmed text check (recipient_name_confirmed is null or length(recipient_name_confirmed) <= 120),
  note text check (note is null or length(note) <= 1000),
  created_at timestamptz not null default pg_catalog.now()
);
create index if not exists courier_delivery_proofs_job_created_idx
  on public.courier_delivery_proofs(job_id, created_at desc);
alter table public.courier_delivery_proofs enable row level security;
revoke all on public.courier_delivery_proofs from public, anon, authenticated;

comment on table public.courier_jobs is
  'Separate courier workflow. Client read access is limited to sender and assigned driver; state changes must use future validated server RPCs.';
comment on table public.courier_job_contacts is
  'Private sender and recipient contact details; no direct client grants. Reveal only through stage-aware server RPCs.';
comment on table public.courier_delivery_secrets is
  'Private pickup and delivery PIN hashes, expiry, attempt counters and lockout state. Never expose PINs or hashes to clients.';
comment on table public.courier_job_events is
  'Server-authored courier status timeline visible only to the sender and assigned driver.';
comment on table public.courier_delivery_proofs is
  'Private proof-of-delivery metadata. A private storage bucket, signed access, retention and moderation are required before use.';

commit;
