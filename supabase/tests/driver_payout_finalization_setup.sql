-- Disposable fixture for TIMOVO's atomic driver payout finalizer.
create role service_role nologin;
create role authenticated nologin;
create role anon nologin;
create schema auth;
create or replace function auth.jwt() returns jsonb
language sql stable
as $$ select coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb, '{}'::jsonb) $$;

create table public.drivers (
 id uuid primary key,
 verification_status text not null
);
create table public.timovo_driver_payout_requests (
 id uuid primary key default gen_random_uuid(),
 driver_id uuid not null references public.drivers(id),
 amount numeric(14,2) not null,
 currency text not null default 'NGN',
 status text not null,
 provider_reference text unique,
 transfer_code text,
 transfer_failure_reason text,
 transfer_initiated_at timestamptz,
 transfer_completed_at timestamptz,
 processed_at timestamptz,
 requested_at timestamptz not null default now(),
 recipient_code text,
 transfer_attempt_count integer not null default 0,
 transfer_submitted_at timestamptz
);
create table public.timovo_driver_earnings_ledger (
 id uuid primary key default gen_random_uuid(),
 driver_id uuid not null references public.drivers(id),
 amount numeric(14,2) not null,
 entry_type text not null,
 currency text not null,
 idempotency_key text not null unique,
 description text not null
);
create table public.timovo_driver_payout_audit (
 id uuid primary key default gen_random_uuid(),
 payout_request_id uuid not null references public.timovo_driver_payout_requests(id),
 action text not null,
 from_status text,
 to_status text,
 provider_reference text,
 event_key text not null unique,
 details jsonb not null default '{}'::jsonb
);

create table public.timovo_driver_payout_recipients (
 driver_id uuid primary key references public.drivers(id),
 recipient_code text not null unique
);
