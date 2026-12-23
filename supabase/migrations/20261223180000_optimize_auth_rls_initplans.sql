-- TIMOVO: cache stable auth context once per statement in RLS predicates.
-- This preserves the existing access conditions; it does not broaden access.
begin;

drop policy if exists driver_reads_own_cancellation_compensation
  on public.driver_cancellation_compensations;
create policy driver_reads_own_cancellation_compensation
  on public.driver_cancellation_compensations
  for select to authenticated
  using (driver_id = (select auth.uid()));

drop policy if exists admin_reads_payout_ledger on public.driver_payout_ledger;
create policy admin_reads_payout_ledger
  on public.driver_payout_ledger
  for select to authenticated
  using (exists (
    select 1 from public.admin_users a
    where a.user_id = (select auth.uid())
  ));

drop policy if exists driver_reads_own_payout_ledger on public.driver_payout_ledger;
create policy driver_reads_own_payout_ledger
  on public.driver_payout_ledger
  for select to authenticated
  using (driver_id = (select auth.uid()));

drop policy if exists driver_reads_own_payout_recipient on public.driver_payout_recipients;
create policy driver_reads_own_payout_recipient
  on public.driver_payout_recipients
  for select to authenticated
  using (driver_id = (select auth.uid()));

drop policy if exists driver_reads_own_payout_transfers on public.driver_payout_transfers;
create policy driver_reads_own_payout_transfers
  on public.driver_payout_transfers
  for select to authenticated
  using (driver_id = (select auth.uid()));

drop policy if exists "TIMOVO admins with MFA can read FairFare fuel history"
  on public.fairfare_fuel_price_history;
create policy "TIMOVO admins with MFA can read FairFare fuel history"
  on public.fairfare_fuel_price_history
  for select to authenticated
  using (
    coalesce((select auth.jwt() ->> 'aal'), 'aal1') = 'aal2'
    and exists (
      select 1 from public.admin_users a
      where a.user_id = (select auth.uid())
    )
    and private.timovo_session_is_active()
  );

drop policy if exists "TIMOVO MFA admins can delete FairFare fuel prices"
  on public.fairfare_fuel_prices;
create policy "TIMOVO MFA admins can delete FairFare fuel prices"
  on public.fairfare_fuel_prices
  for delete to authenticated
  using (
    private.timovo_session_is_active()
    and coalesce((select auth.jwt() ->> 'aal'), 'aal1') = 'aal2'
    and exists (
      select 1 from public.admin_users a
      where a.user_id = (select auth.uid())
    )
  );

drop policy if exists "TIMOVO MFA admins can insert FairFare fuel prices"
  on public.fairfare_fuel_prices;
create policy "TIMOVO MFA admins can insert FairFare fuel prices"
  on public.fairfare_fuel_prices
  for insert to authenticated
  with check (
    private.timovo_session_is_active()
    and coalesce((select auth.jwt() ->> 'aal'), 'aal1') = 'aal2'
    and exists (
      select 1 from public.admin_users a
      where a.user_id = (select auth.uid())
    )
    and verified_by = (select auth.uid())
  );

drop policy if exists "TIMOVO MFA admins can update FairFare fuel prices"
  on public.fairfare_fuel_prices;
create policy "TIMOVO MFA admins can update FairFare fuel prices"
  on public.fairfare_fuel_prices
  for update to authenticated
  using (
    private.timovo_session_is_active()
    and coalesce((select auth.jwt() ->> 'aal'), 'aal1') = 'aal2'
    and exists (
      select 1 from public.admin_users a
      where a.user_id = (select auth.uid())
    )
  )
  with check (
    private.timovo_session_is_active()
    and coalesce((select auth.jwt() ->> 'aal'), 'aal1') = 'aal2'
    and exists (
      select 1 from public.admin_users a
      where a.user_id = (select auth.uid())
    )
    and verified_by = (select auth.uid())
  );

drop policy if exists parcel_delivery_claims_admin_mfa_read
  on public.parcel_delivery_claims;
create policy parcel_delivery_claims_admin_mfa_read
  on public.parcel_delivery_claims
  for select to authenticated
  using (
    private.timovo_session_is_active()
    and coalesce((select auth.jwt() ->> 'aal'), 'aal1') = 'aal2'
    and exists (
      select 1 from public.admin_users a
      where a.user_id = (select auth.uid())
    )
  );

drop policy if exists parcel_delivery_claims_participant_read
  on public.parcel_delivery_claims;
create policy parcel_delivery_claims_participant_read
  on public.parcel_delivery_claims
  for select to authenticated
  using (
    private.timovo_session_is_active()
    and (
      claimant_id = (select auth.uid())
      or exists (
        select 1 from public.bookings b
        where b.id = parcel_delivery_claims.booking_id
          and (b.customer_id = (select auth.uid()) or b.driver_id = (select auth.uid()))
      )
    )
  );

drop policy if exists parcel_evidence_assigned_driver_insert
  on public.parcel_delivery_evidence;
create policy parcel_evidence_assigned_driver_insert
  on public.parcel_delivery_evidence
  for insert to authenticated
  with check (
    private.timovo_session_is_active()
    and uploaded_by = (select auth.uid())
    and object_path like booking_id::text || '/' || (select auth.uid())::text || '/%'
    and exists (
      select 1 from public.bookings b
      where b.id = parcel_delivery_evidence.booking_id
        and b.driver_id = (select auth.uid())
        and b.service_type = 'express'
        and b.status = any (array['accepted','arrived','in_progress']::text[])
    )
    and not exists (
      select 1 from public.admin_users a
      where a.user_id = (select auth.uid())
    )
  );

drop policy if exists parcel_evidence_participants_read
  on public.parcel_delivery_evidence;
create policy parcel_evidence_participants_read
  on public.parcel_delivery_evidence
  for select to authenticated
  using (
    private.timovo_session_is_active()
    and exists (
      select 1 from public.bookings b
      where b.id = parcel_delivery_evidence.booking_id
        and (b.customer_id = (select auth.uid()) or b.driver_id = (select auth.uid()))
    )
  );

commit;
