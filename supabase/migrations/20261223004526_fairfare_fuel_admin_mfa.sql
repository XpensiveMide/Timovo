-- Fuel-price changes are privileged admin operations and require MFA (AAL2).
drop policy if exists "TIMOVO MFA required for FairFare fuel inserts" on public.fairfare_fuel_prices;
create policy "TIMOVO MFA required for FairFare fuel inserts"
  on public.fairfare_fuel_prices as restrictive for insert to authenticated
  with check (
    coalesce((select auth.jwt())->>'aal','aal1') = 'aal2'
    and exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
  );

drop policy if exists "TIMOVO MFA required for FairFare fuel updates" on public.fairfare_fuel_prices;
create policy "TIMOVO MFA required for FairFare fuel updates"
  on public.fairfare_fuel_prices as restrictive for update to authenticated
  using (
    coalesce((select auth.jwt())->>'aal','aal1') = 'aal2'
    and exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
  )
  with check (
    coalesce((select auth.jwt())->>'aal','aal1') = 'aal2'
    and exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
  );

drop policy if exists "TIMOVO MFA required for FairFare fuel deletes" on public.fairfare_fuel_prices;
create policy "TIMOVO MFA required for FairFare fuel deletes"
  on public.fairfare_fuel_prices as restrictive for delete to authenticated
  using (
    coalesce((select auth.jwt())->>'aal','aal1') = 'aal2'
    and exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
  );
