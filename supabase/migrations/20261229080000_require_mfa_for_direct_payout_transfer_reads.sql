-- Payout-transfer activity is private account data. Direct SELECT policies must
-- enforce the same active-session and MFA boundary as the payout ledger.
drop policy if exists driver_reads_own_payout_transfers on public.driver_payout_transfers;
create policy driver_reads_own_payout_transfers on public.driver_payout_transfers
for select to authenticated using (
  private.timovo_session_is_active()
  and driver_id=auth.uid()
);

drop policy if exists admin_reads_payout_transfers on public.driver_payout_transfers;
create policy admin_reads_payout_transfers on public.driver_payout_transfers
for select to authenticated using (
  private.timovo_session_is_active()
  and exists(select 1 from public.admin_users a where a.user_id=auth.uid())
  and coalesce(auth.jwt()->>'aal','aal1')='aal2'
);
