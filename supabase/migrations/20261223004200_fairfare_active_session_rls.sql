-- FairFare records must honor TIMOVO's device-session revocation rules.
-- RESTRICTIVE policies combine with existing owner/admin policies using AND.
drop policy if exists "TIMOVO active session required for FairFare vehicle costs" on public.vehicle_cost_profiles;
create policy "TIMOVO active session required for FairFare vehicle costs"
  on public.vehicle_cost_profiles
  as restrictive
  for all
  to authenticated
  using (private.timovo_session_is_active())
  with check (private.timovo_session_is_active());

drop policy if exists "TIMOVO active session required for FairFare fuel prices" on public.fairfare_fuel_prices;
create policy "TIMOVO active session required for FairFare fuel prices"
  on public.fairfare_fuel_prices
  as restrictive
  for all
  to authenticated
  using (private.timovo_session_is_active())
  with check (private.timovo_session_is_active());
