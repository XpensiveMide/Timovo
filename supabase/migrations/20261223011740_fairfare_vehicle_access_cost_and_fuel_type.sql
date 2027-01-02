-- Extend FairFare vehicle economics to cover access/lease costs and vehicle fuel type.
alter table public.vehicle_cost_profiles
  add column if not exists vehicle_access_cost_per_trip numeric(12,2) not null default 0
    check (vehicle_access_cost_per_trip >= 0 and vehicle_access_cost_per_trip <= 10000000),
  add column if not exists fuel_type text not null default 'petrol'
    check (fuel_type in ('petrol','diesel'));

comment on column public.vehicle_cost_profiles.vehicle_access_cost_per_trip is
  'Driver-entered per-trip allocation for rental, lease, finance or partner vehicle-owner charges; zero only when no such charge applies.';
comment on column public.vehicle_cost_profiles.fuel_type is
  'Fuel type for this specific vehicle; used to match verified local fuel-price records.';
