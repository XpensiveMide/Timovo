-- Disposable schema fixture for the FairFare operational readiness function.
create schema if not exists auth;
create schema if not exists private;

create or replace function auth.uid()
returns uuid language sql stable
as $$ select '00000000-0000-4000-8000-000000000001'::uuid $$;

create or replace function auth.jwt()
returns jsonb language sql stable
as $$ select '{"aal":"aal2"}'::jsonb $$;

create or replace function private.timovo_session_is_active()
returns boolean language sql stable
as $$ select true $$;

create table public.admin_users(user_id uuid primary key);
create table public.drivers(
  id uuid primary key,
  verification_status text not null,
  is_available boolean not null,
  operating_state text,
  operating_city text
);
create table public.vehicles(
  id uuid primary key,
  driver_id uuid not null,
  vehicle_type text not null,
  verification_status text not null
);
create table public.vehicle_cost_profiles(
  id uuid primary key default gen_random_uuid(),
  driver_id uuid not null,
  vehicle_id uuid not null,
  litres_per_100km numeric,
  maintenance_per_km numeric,
  depreciation_per_km numeric,
  driver_time_value_per_hour numeric,
  trip_overhead numeric,
  target_driver_earnings numeric,
  vehicle_access_type text,
  vehicle_access_cost_per_trip numeric,
  fuel_type text,
  parcel_handling_minutes numeric,
  parcel_cost_per_kg numeric,
  parcel_cost_per_litre_volume numeric,
  fragile_parcel_surcharge numeric
);
create table public.fairfare_fuel_prices(
  id uuid primary key default gen_random_uuid(),
  country text not null,
  state text not null,
  city text not null,
  fuel_type text not null,
  price_per_litre numeric not null,
  currency text not null,
  source_name text not null,
  source_url text,
  observed_at timestamptz not null,
  verified_at timestamptz not null
);
create table public.driver_payout_recipients(
  id uuid primary key default gen_random_uuid(),
  driver_id uuid not null,
  status text not null,
  currency text not null,
  recipient_code text,
  confirmed_by_driver_at timestamptz
);
create table public.service_cities(
  id uuid primary key default gen_random_uuid(),
  country text not null,
  state text not null,
  city text not null,
  is_active boolean not null
);
insert into public.admin_users(user_id) values ('00000000-0000-4000-8000-000000000001');
