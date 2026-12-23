drop policy if exists admin_manage_cancellation_reviews on public.driver_cancellation_reviews;
create policy admin_manage_cancellation_reviews on public.driver_cancellation_reviews
for all to authenticated using (
 exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
 and coalesce((select auth.jwt()->>'aal'),'aal1')='aal2'
) with check (
 exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
 and coalesce((select auth.jwt()->>'aal'),'aal1')='aal2'
);

drop policy if exists admin_manage_payment_disputes on public.driver_payment_disputes;
create policy admin_manage_payment_disputes on public.driver_payment_disputes
for all to authenticated using (
 exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
 and coalesce((select auth.jwt()->>'aal'),'aal1')='aal2'
) with check (
 exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
 and coalesce((select auth.jwt()->>'aal'),'aal1')='aal2'
);
