alter table public.vehicle_cost_profiles
  add column if not exists vehicle_access_type text not null default 'owned';

alter table public.vehicle_cost_profiles
  drop constraint if exists vehicle_cost_profiles_vehicle_access_type_check;

alter table public.vehicle_cost_profiles
  add constraint vehicle_cost_profiles_vehicle_access_type_check
  check (vehicle_access_type in ('owned','rented','financed','leased'));
