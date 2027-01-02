-- Drivers may inspect only their own cancellation-compensation records while
-- their TIMOVO session remains active. Administrator review uses its MFA RPC.
drop policy if exists driver_reads_own_cancellation_compensation on public.driver_cancellation_compensations;
create policy driver_reads_own_cancellation_compensation on public.driver_cancellation_compensations
for select to authenticated using (
  private.timovo_session_is_active()
  and driver_id=auth.uid()
);
