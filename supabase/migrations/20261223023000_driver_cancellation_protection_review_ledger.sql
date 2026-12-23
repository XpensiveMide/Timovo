create table if not exists public.driver_cancellation_reviews (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete restrict,
  driver_id uuid not null references public.drivers(id) on delete restrict,
  cancelled_by uuid not null,
  cancellation_reason text not null,
  trip_status_before_cancel text not null,
  driver_was_assigned boolean not null default true,
  review_status text not null default 'pending'
    check (review_status in ('pending','reviewed_driver_protected','reviewed_no_compensation','needs_more_information')),
  admin_note text,
  reviewed_by uuid references public.admin_users(user_id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  unique (booking_id)
);
alter table public.driver_cancellation_reviews enable row level security;
revoke all on public.driver_cancellation_reviews from public,anon,authenticated;
grant select,insert,update,delete on public.driver_cancellation_reviews to authenticated;
drop policy if exists driver_read_own_cancellation_reviews on public.driver_cancellation_reviews;
create policy driver_read_own_cancellation_reviews on public.driver_cancellation_reviews
for select to authenticated using (driver_id = (select auth.uid()));
drop policy if exists admin_manage_cancellation_reviews on public.driver_cancellation_reviews;
create policy admin_manage_cancellation_reviews on public.driver_cancellation_reviews
for all to authenticated using (
 exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
) with check (
 exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
);
create or replace function public.record_driver_cancellation_review()
returns trigger language plpgsql security definer set search_path = ''
as $function$
begin
  if new.status = 'cancelled' and old.status is distinct from 'cancelled'
     and old.driver_id is not null and new.driver_id is not null then
    insert into public.driver_cancellation_reviews(
      booking_id,driver_id,cancelled_by,cancellation_reason,trip_status_before_cancel,driver_was_assigned
    ) values (
      new.id,old.driver_id,coalesce(new.cancelled_by,old.customer_id),
      coalesce(nullif(pg_catalog.btrim(new.cancellation_reason),''),'No reason recorded'),
      old.status,true
    ) on conflict (booking_id) do nothing;
  end if;
  return new;
end;
$function$;
revoke all on function public.record_driver_cancellation_review() from public,anon,authenticated;
drop trigger if exists record_driver_cancellation_review on public.bookings;
create trigger record_driver_cancellation_review after update of status on public.bookings
for each row execute function public.record_driver_cancellation_review();
create index if not exists driver_cancellation_reviews_driver_created_idx
on public.driver_cancellation_reviews(driver_id,created_at desc);
