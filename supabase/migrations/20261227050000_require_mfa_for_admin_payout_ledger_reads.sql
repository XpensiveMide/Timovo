-- Require a live TIMOVO session and MFA for human administrator access to payout ledger rows.
-- Drivers may continue to read only their own ledger rows through the separate driver policy.
drop policy if exists admin_reads_payout_ledger on public.driver_payout_ledger;

create policy admin_reads_payout_ledger
on public.driver_payout_ledger
for select
to authenticated
using (
  private.timovo_session_is_active()
  and coalesce(auth.jwt()->>'aal','aal1') = 'aal2'
  and exists (
    select 1
    from public.admin_users a
    where a.user_id = auth.uid()
  )
);
