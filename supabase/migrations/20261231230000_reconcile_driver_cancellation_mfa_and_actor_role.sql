-- Reconcile both distinct 20261223032000 migration effects in one uniquely
-- versioned migration. The earlier version collision must never decide whether
-- actor classification or administrator MFA policy is present.
alter table public.driver_cancellation_reviews
  add column if not exists cancelled_by_role text;

update public.driver_cancellation_reviews
set cancelled_by_role='unknown'
where cancelled_by_role is null;

alter table public.driver_cancellation_reviews
  alter column cancelled_by_role set default 'unknown',
  alter column cancelled_by_role set not null;

alter table public.driver_cancellation_reviews
  drop constraint if exists driver_cancellation_reviews_cancelled_by_role_check;

alter table public.driver_cancellation_reviews
  add constraint driver_cancellation_reviews_cancelled_by_role_check
  check (cancelled_by_role in ('driver','passenger','admin_or_system','unknown'));

drop policy if exists admin_manage_cancellation_reviews
  on public.driver_cancellation_reviews;
create policy admin_manage_cancellation_reviews
  on public.driver_cancellation_reviews
  for all to authenticated
  using (
    private.timovo_session_is_active()
    and exists (
      select 1 from public.admin_users a
      where a.user_id=(select auth.uid())
    )
    and coalesce((select auth.jwt()->>'aal'),'aal1')='aal2'
  )
  with check (
    private.timovo_session_is_active()
    and exists (
      select 1 from public.admin_users a
      where a.user_id=(select auth.uid())
    )
    and coalesce((select auth.jwt()->>'aal'),'aal1')='aal2'
  );

drop policy if exists admin_manage_payment_disputes
  on public.driver_payment_disputes;
create policy admin_manage_payment_disputes
  on public.driver_payment_disputes
  for all to authenticated
  using (
    private.timovo_session_is_active()
    and exists (
      select 1 from public.admin_users a
      where a.user_id=(select auth.uid())
    )
    and coalesce((select auth.jwt()->>'aal'),'aal1')='aal2'
  )
  with check (
    private.timovo_session_is_active()
    and exists (
      select 1 from public.admin_users a
      where a.user_id=(select auth.uid())
    )
    and coalesce((select auth.jwt()->>'aal'),'aal1')='aal2'
  );
