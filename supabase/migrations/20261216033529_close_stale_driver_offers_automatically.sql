create or replace function private.close_stale_driver_offers()
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_closed integer := 0;
begin
  with stale as (
    select o.id,o.booking_id,o.driver_id,
      case
        when b.status='cancelled' then 'The passenger cancelled this booking.'
        when b.status in ('accepted','arrived','in_progress','completed') then 'Another driver has been assigned or the trip has progressed.'
        when b.status<>'pending' then 'This booking is no longer accepting fare offers.'
        when b.scheduled_at is not null and b.scheduled_at<=pg_catalog.now() then 'The scheduled pickup time has passed.'
        else 'This request is no longer available.'
      end as reason
    from public.driver_offers o
    join public.bookings b on b.id=o.booking_id
    where o.status='pending'
      and (
        b.status<>'pending'
        or (b.scheduled_at is not null and b.scheduled_at<=pg_catalog.now())
      )
    for update of o skip locked
  ),
  closed as (
    update public.driver_offers o
    set status='rejected',
        negotiation_status=case when o.negotiation_status in ('countered','driver_countered') then 'rejected' else o.negotiation_status end,
        counter_response_at=case when o.negotiation_status in ('countered','driver_countered') then pg_catalog.now() else o.counter_response_at end
    from stale s
    where o.id=s.id
    returning o.id,o.booking_id,o.driver_id
  ),
  notices as (
    insert into public.notifications(user_id,booking_id,notification_type,title,body)
    select c.driver_id,c.booking_id,'driver_offer_closed','Fare offer closed',
      s.reason || ' Your fare offer is no longer active.'
    from closed c
    join stale s on s.id=c.id
    where not exists (
      select 1 from public.notifications n
      where n.user_id=c.driver_id and n.booking_id=c.booking_id
        and n.notification_type='driver_offer_closed'
    )
    returning 1
  )
  select count(*)::integer into v_closed from closed;

  return v_closed;
end;
$function$;

revoke all on function private.close_stale_driver_offers() from public, anon, authenticated;

do $schedule$
begin
  if not exists(select 1 from cron.job where jobname='timovo-close-stale-driver-offers') then
    perform cron.schedule(
      'timovo-close-stale-driver-offers',
      '*/5 * * * *',
      'select private.close_stale_driver_offers();'
    );
  end if;
end;
$schedule$;