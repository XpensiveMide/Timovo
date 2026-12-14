-- Automatically expire only unassigned pending bookings.
-- Immediate requests get a 30-minute response window. Scheduled requests
-- expire at their pickup time if no driver has been assigned.

begin;

create extension if not exists pg_cron with schema pg_catalog;

create index if not exists bookings_pending_immediate_expiry_idx
on public.bookings (created_at, id)
where status = 'pending' and driver_id is null and scheduled_at is null;

create index if not exists bookings_pending_scheduled_expiry_idx
on public.bookings (scheduled_at, id)
where status = 'pending' and driver_id is null and scheduled_at is not null;

create or replace function private.expire_unassigned_pending_bookings()
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_expired_ids uuid[];
  v_count integer;
begin
  with candidates as materialized (
    select b.id
    from public.bookings b
    where b.status = 'pending'
      and b.driver_id is null
      and (
        (b.scheduled_at is not null and b.scheduled_at <= pg_catalog.now())
        or
        (b.scheduled_at is null and b.created_at <= pg_catalog.now() - interval '30 minutes')
      )
    order by coalesce(b.scheduled_at, b.created_at), b.id
    for update skip locked
    limit 200
  ),
  expired as (
    update public.bookings b
    set status = 'cancelled',
        cancelled_at = pg_catalog.now(),
        cancelled_by = null,
        cancellation_reason = case
          when b.scheduled_at is not null
            then 'Automatically expired: scheduled pickup time passed before driver assignment.'
          else 'Automatically expired: no driver accepted within 30 minutes.'
        end
    from candidates c
    where b.id = c.id
      and b.status = 'pending'
      and b.driver_id is null
    returning b.id
  )
  select coalesce(pg_catalog.array_agg(e.id), array[]::uuid[])
  into v_expired_ids
  from expired e;

  v_count := pg_catalog.cardinality(v_expired_ids);

  if v_count > 0 then
    update public.driver_offers
    set status = 'rejected'
    where booking_id = any(v_expired_ids)
      and status = 'pending';
  end if;

  return v_count;
end;
$function$;

revoke all on function private.expire_unassigned_pending_bookings() from public, anon, authenticated;
grant execute on function private.expire_unassigned_pending_bookings() to postgres;

commit;

-- Schedule once per minute after the migration is applied:
-- select cron.schedule(
--   'timovo-expire-unassigned-pending-bookings',
--   '* * * * *',
--   'select private.expire_unassigned_pending_bookings();'
-- );
