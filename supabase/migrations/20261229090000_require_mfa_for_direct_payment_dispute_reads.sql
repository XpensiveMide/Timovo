-- Direct dispute-table access must enforce the same session and MFA checks
-- as the privileged dispute review RPC.
drop policy if exists driver_read_own_payment_disputes on public.driver_payment_disputes;
create policy driver_read_own_payment_disputes on public.driver_payment_disputes
for select to authenticated using (
  private.timovo_session_is_active()
  and driver_id=(select auth.uid())
);

drop policy if exists admin_manage_payment_disputes on public.driver_payment_disputes;
create policy admin_manage_payment_disputes on public.driver_payment_disputes
for all to authenticated
using (
  private.timovo_session_is_active()
  and exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
  and coalesce(auth.jwt()->>'aal','aal1')='aal2'
)
with check (
  private.timovo_session_is_active()
  and exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
  and coalesce(auth.jwt()->>'aal','aal1')='aal2'
);
