-- TIMOVO FairFare: driver-owned vehicle operating-cost profiles.
-- Values are driver-entered and are not treated as verified market prices.
create table if not exists public.vehicle_cost_profiles (
  id uuid primary key default gen_random_uuid(),
  driver_id uuid not null references public.drivers(id) on delete cascade,
  vehicle_id uuid not null references public.vehicles(id) on delete cascade,
  litres_per_100km numeric(8,3) not null check (litres_per_100km > 0 and litres_per_100km <= 100),
  maintenance_per_km numeric(12,2) not null default 0 check (maintenance_per_km >= 0 and maintenance_per_km <= 100000),
  depreciation_per_km numeric(12,2) not null default 0 check (depreciation_per_km >= 0 and depreciation_per_km <= 100000),
  driver_time_value_per_hour numeric(12,2) not null default 0 check (driver_time_value_per_hour >= 0 and driver_time_value_per_hour <= 1000000),
  trip_overhead numeric(12,2) not null default 0 check (trip_overhead >= 0 and trip_overhead <= 1000000),
  target_driver_earnings numeric(12,2) not null default 0 check (target_driver_earnings >= 0 and target_driver_earnings <= 10000000),
  currency text not null default 'NGN' check (currency = 'NGN'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint vehicle_cost_profiles_vehicle_unique unique (vehicle_id),
  constraint vehicle_cost_profiles_driver_vehicle_unique unique (driver_id, vehicle_id)
);
create index if not exists vehicle_cost_profiles_driver_idx on public.vehicle_cost_profiles(driver_id);
alter table public.vehicle_cost_profiles enable row level security;
drop policy if exists "Drivers can view own vehicle cost profiles" on public.vehicle_cost_profiles;
create policy "Drivers can view own vehicle cost profiles" on public.vehicle_cost_profiles
for select to authenticated using (
  driver_id = (select auth.uid()) and exists (
    select 1 from public.vehicles v where v.id=vehicle_cost_profiles.vehicle_id and v.driver_id=(select auth.uid())
  )
);
drop policy if exists "Drivers can create own vehicle cost profiles" on public.vehicle_cost_profiles;
create policy "Drivers can create own vehicle cost profiles" on public.vehicle_cost_profiles
for insert to authenticated with check (
  driver_id = (select auth.uid()) and exists (
    select 1 from public.vehicles v where v.id=vehicle_cost_profiles.vehicle_id and v.driver_id=(select auth.uid())
  )
);
drop policy if exists "Drivers can update own vehicle cost profiles" on public.vehicle_cost_profiles;
create policy "Drivers can update own vehicle cost profiles" on public.vehicle_cost_profiles
for update to authenticated using (
  driver_id = (select auth.uid()) and exists (
    select 1 from public.vehicles v where v.id=vehicle_cost_profiles.vehicle_id and v.driver_id=(select auth.uid())
  )
) with check (
  driver_id = (select auth.uid()) and exists (
    select 1 from public.vehicles v where v.id=vehicle_cost_profiles.vehicle_id and v.driver_id=(select auth.uid())
  )
);
grant select,insert,update on public.vehicle_cost_profiles to authenticated;
revoke all on public.vehicle_cost_profiles from anon;
