-- Minimal isolated PostgreSQL fixture for the TIMOVO refund reconciliation RPC.
-- This is intentionally not a copy of production data or a full TIMOVO schema.
create role service_role nologin;
create role authenticated nologin;
create role anon nologin;

create table public.trip_payment_attempts (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null,
  payer_id uuid not null,
  provider text not null,
  provider_reference text not null,
  idempotency_key text not null,
  amount numeric(12,2) not null check (amount >= 100),
  currency text not null check (currency = 'NGN'),
  status text not null check (status in (
    'created','pending','succeeded','failed','cancelled','partially_refunded','refunded'
  )),
  amount_refunded numeric(12,2) not null default 0
    check (amount_refunded >= 0 and amount_refunded <= amount),
  failure_code text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  paid_at timestamptz,
  refunded_at timestamptz,
  checkout_url text
);


-- Minimal authentication/admin/refund-request fixture for the single-use claim RPC.
create schema auth;
create table public.admin_users (user_id uuid primary key);
create table public.trip_refund_requests (
  id uuid primary key default gen_random_uuid(),
  payment_attempt_id uuid not null references public.trip_payment_attempts(id),
  booking_id uuid not null,
  passenger_id uuid not null,
  amount numeric(12,2) not null check (amount > 0),
  currency text not null default 'NGN',
  passenger_reason text not null,
  status text not null default 'requested',
  provider_refund_id text,
  provider_refund_reference text,
  provider_status text,
  updated_at timestamptz not null default now()
);
create function auth.uid() returns uuid
language sql stable
as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
create function auth.jwt() returns jsonb
language sql stable
as $$ select jsonb_build_object('aal', coalesce(current_setting('request.jwt.claim.aal', true), 'aal1')) $$;
