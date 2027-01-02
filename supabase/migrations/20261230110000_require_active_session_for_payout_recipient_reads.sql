-- Direct reads of payout destination details require a live TIMOVO session.
-- Keep this driver-only policy narrow; privileged support/admin workflows
-- should use their separately authorized RPCs rather than broad table access.
drop policy if exists driver_reads_own_payout_recipient on public.driver_payout_recipients;

create policy driver_reads_own_payout_recipient
on public.driver_payout_recipients
for select
to authenticated
using (
  private.timovo_session_is_active()
  and driver_id = (select auth.uid())
);
