-- Direct driver payout-ledger reads must not bypass administrator MFA.
-- Drivers retain access only to their own ledger rows; administrators need an
-- active TIMOVO session and aal2 for any direct ledger visibility.
drop policy if exists driver_reads_own_payout_ledger on public.driver_payout_ledger;
create policy driver_reads_own_payout_ledger on public.driver_payout_ledger
for select to authenticated using (
  private.timovo_session_is_active()
  and driver_id=auth.uid()
);

drop policy if exists admin_reads_payout_ledger on public.driver_payout_ledger;
create policy admin_reads_payout_ledger on public.driver_payout_ledger
for select to authenticated using (
  private.timovo_session_is_active()
  and exists(select 1 from public.admin_users a where a.user_id=auth.uid())
  and coalesce(auth.jwt()->>'aal','aal1')='aal2'
);
