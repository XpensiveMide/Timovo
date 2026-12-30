-- Close direct-read session gaps on financial records.
-- Permissive SELECT policies OR together, so every SELECT path must include
-- the active-session check. Administrative financial reads additionally
-- require a verified aal2 JWT. Driver reads remain strictly owner-scoped.

-- Payout ledger: drivers see their own rows; administrators require MFA.
drop policy if exists driver_reads_own_payout_ledger on public.driver_payout_ledger;
drop policy if exists admin_reads_payout_ledger on public.driver_payout_ledger;
create policy driver_reads_own_payout_ledger
  on public.driver_payout_ledger
  for select to authenticated
  using (
    private.timovo_session_is_active()
    and driver_id=(select auth.uid())
  );
create policy admin_reads_payout_ledger
  on public.driver_payout_ledger
  for select to authenticated
  using (
    private.timovo_session_is_active()
    and exists (
      select 1 from public.admin_users a
      where a.user_id=(select auth.uid())
    )
    and coalesce((select auth.jwt())->>'aal','aal1')='aal2'
  );

-- Payout transfers expose settlement and provider references.
drop policy if exists driver_reads_own_payout_transfers on public.driver_payout_transfers;
create policy driver_reads_own_payout_transfers
  on public.driver_payout_transfers
  for select to authenticated
  using (
    private.timovo_session_is_active()
    and driver_id=(select auth.uid())
  );

-- Recipient bank details: owner session or admin session plus MFA.
drop policy if exists driver_reads_own_payout_recipient on public.driver_payout_recipients;
drop policy if exists admin_reads_payout_recipients on public.driver_payout_recipients;
create policy driver_reads_own_payout_recipient
  on public.driver_payout_recipients
  for select to authenticated
  using (
    private.timovo_session_is_active()
    and driver_id=(select auth.uid())
  );
create policy admin_reads_payout_recipients
  on public.driver_payout_recipients
  for select to authenticated
  using (
    private.timovo_session_is_active()
    and exists (
      select 1 from public.admin_users a
      where a.user_id=(select auth.uid())
    )
    and coalesce((select auth.jwt())->>'aal','aal1')='aal2'
  );

-- Driver payment disputes are owner-scoped; no direct admin policy is added.
drop policy if exists driver_read_own_payment_disputes on public.driver_payment_disputes;
drop policy if exists driver_reads_own_payment_disputes on public.driver_payment_disputes;
create policy driver_read_own_payment_disputes
  on public.driver_payment_disputes
  for select to authenticated
  using (
    private.timovo_session_is_active()
    and driver_id=(select auth.uid())
  );

-- Cancellation compensation rows are also owner-scoped.
drop policy if exists driver_reads_own_cancellation_compensation on public.driver_cancellation_compensations;
create policy driver_reads_own_cancellation_compensation
  on public.driver_cancellation_compensations
  for select to authenticated
  using (
    private.timovo_session_is_active()
    and driver_id=(select auth.uid())
  );

-- Refund requests have a separate permissive ALL policy. The SELECT policy
-- must independently enforce session validity or that policy can be OR-bypassed.
drop policy if exists trip_refund_requests_select_own_or_admin on public.trip_refund_requests;
create policy trip_refund_requests_select_own_or_admin
  on public.trip_refund_requests
  for select to authenticated
  using (
    private.timovo_session_is_active()
    and (
      passenger_id=(select auth.uid())
      or (
        exists (
          select 1 from public.admin_users a
          where a.user_id=(select auth.uid())
        )
        and coalesce((select auth.jwt())->>'aal','aal1')='aal2'
      )
    )
  );
