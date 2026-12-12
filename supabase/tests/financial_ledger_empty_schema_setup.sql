-- Disposable empty schema used only to validate the settlement migration DDL.
-- No user, driver, vehicle, booking, payment or payout rows are inserted.
create extension if not exists pgcrypto;

create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;

create schema auth;
create table auth.users (
  id uuid primary key,
  raw_user_meta_data jsonb not null default '{}'::jsonb
);
create function auth.uid() returns uuid language sql stable as $uid$ select null::uuid $uid$;
create function auth.jwt() returns jsonb language sql stable as $jwt$ select '{}'::jsonb $jwt$;

create table public.profiles (
  id uuid primary key references auth.users(id),
  full_name text
);
create table public.admin_users (
  user_id uuid primary key references auth.users(id)
);
create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id),
  booking_id uuid,
  notification_type text not null,
  title text not null,
  body text not null,
  created_at timestamptz not null default now()
);
create function public.assert_admin_mfa() returns void
language plpgsql as $admin$ begin raise exception 'Admin fixture only'; end $admin$;

create table public.drivers (
  id uuid primary key,
  verification_status text not null default 'pending'
);

create table public.vehicles (
  id uuid primary key,
  driver_id uuid not null references public.drivers(id),
  verification_status text not null default 'pending'
);

create table public.vehicle_verification_documents (
  id uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null references public.vehicles(id),
  verification_status text not null default 'pending'
);

-- Model an existing Supabase Realtime publication so the migration must
-- preserve its current membership and add the vehicles table idempotently.
create publication supabase_realtime
  for table public.vehicle_verification_documents;

create table public.bookings (
  id uuid primary key,
  customer_id uuid not null references auth.users(id),
  driver_id uuid references public.drivers(id),
  vehicle_id uuid references public.vehicles(id),
  agreed_fare numeric(12,2),
  currency text not null default 'NGN',
  status text not null default 'pending'
);

create table public.trip_payment_attempts (
  id uuid primary key,
  booking_id uuid not null references public.bookings(id),
  amount numeric(12,2) not null,
  amount_refunded numeric(12,2) not null default 0,
  currency text not null default 'NGN',
  status text not null default 'pending',
  paid_at timestamptz
);

create table public.timovo_privacy_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  request_type text not null check (request_type = any (array['data_access','profile_correction','account_deletion'])),
  details text not null default '',
  status text not null default 'pending' check (status = any (array['pending','under_review','completed','rejected'])),
  admin_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  reviewed_at timestamptz
);
