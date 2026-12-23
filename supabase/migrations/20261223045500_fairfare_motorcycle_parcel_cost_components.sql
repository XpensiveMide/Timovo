alter table public.vehicle_cost_profiles
  add column if not exists parcel_cost_per_kg numeric not null default 0,
  add column if not exists parcel_cost_per_litre_volume numeric not null default 0,
  add column if not exists fragile_parcel_surcharge numeric not null default 0;

alter table public.vehicle_cost_profiles
  drop constraint if exists vehicle_cost_profiles_parcel_costs_check;
alter table public.vehicle_cost_profiles
  add constraint vehicle_cost_profiles_parcel_costs_check
  check (
    parcel_cost_per_kg between 0 and 100000
    and parcel_cost_per_litre_volume between 0 and 100000
    and fragile_parcel_surcharge between 0 and 100000
  );