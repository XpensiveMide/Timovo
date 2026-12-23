alter table public.vehicle_cost_profiles
 add column if not exists trip_time_buffer_minutes numeric(6,2),
 add column if not exists fuel_buffer_percent numeric(5,2);
alter table public.vehicle_cost_profiles
 add constraint vehicle_cost_profiles_trip_time_buffer_range
 check (trip_time_buffer_minutes is null or trip_time_buffer_minutes between 0 and 180),
 add constraint vehicle_cost_profiles_fuel_buffer_range
 check (fuel_buffer_percent is null or fuel_buffer_percent between 0 and 100);
