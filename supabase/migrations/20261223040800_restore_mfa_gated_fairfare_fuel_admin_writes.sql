create policy "TIMOVO MFA admins can insert FairFare fuel prices"
on public.fairfare_fuel_prices as permissive for insert to authenticated
with check (
  private.timovo_session_is_active()
  and coalesce(auth.jwt()->>'aal','aal1')='aal2'
  and exists (select 1 from public.admin_users a where a.user_id=auth.uid())
  and verified_by=auth.uid()
);

create policy "TIMOVO MFA admins can update FairFare fuel prices"
on public.fairfare_fuel_prices as permissive for update to authenticated
using (
  private.timovo_session_is_active()
  and coalesce(auth.jwt()->>'aal','aal1')='aal2'
  and exists (select 1 from public.admin_users a where a.user_id=auth.uid())
)
with check (
  private.timovo_session_is_active()
  and coalesce(auth.jwt()->>'aal','aal1')='aal2'
  and exists (select 1 from public.admin_users a where a.user_id=auth.uid())
  and verified_by=auth.uid()
);

create policy "TIMOVO MFA admins can delete FairFare fuel prices"
on public.fairfare_fuel_prices as permissive for delete to authenticated
using (
  private.timovo_session_is_active()
  and coalesce(auth.jwt()->>'aal','aal1')='aal2'
  and exists (select 1 from public.admin_users a where a.user_id=auth.uid())
);
