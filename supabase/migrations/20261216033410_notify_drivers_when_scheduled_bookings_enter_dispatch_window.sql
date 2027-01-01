create or replace function private.notify_drivers_of_scheduled_bookings_entering_dispatch_window()
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_inserted integer := 0;
begin
  with eligible_notifications as (
    select distinct
      d.id as user_id,
      b.id as booking_id,
      'driver_scheduled_booking_request'::text as notification_type,
      'Scheduled trip is now open for offers'::text as title,
      'A scheduled ' || pg_catalog.replace(b.vehicle_type, '_', ' ') ||
      ' request in ' || b.city || ', ' || b.state ||
      ' is now within the dispatch window. Open Available booking requests to review it and send a fare offer.' as body
    from public.bookings b
    join public.drivers d
      on d.verification_status = 'approved'
     and d.is_available is true
     and pg_catalog.lower(d.operating_state) = pg_catalog.lower(b.state)
     and pg_catalog.lower(d.operating_city) = pg_catalog.lower(b.city)
    join public.driver_presence dp
      on dp.driver_id = d.id
     and dp.updated_at >= pg_catalog.now() - interval '90 seconds'
     and dp.latitude between -90 and 90
     and dp.longitude between -180 and 180
    where b.status = 'pending'
      and b.driver_id is null
      and b.scheduled_at > pg_catalog.now()
      and b.scheduled_at <= pg_catalog.now() + interval '30 minutes'
      and b.vehicle_type in ('motorcycle','car','van','truck')
      and exists (
        select 1 from public.service_cities sc
        where sc.country = 'Nigeria'
          and sc.is_active = true
          and pg_catalog.lower(sc.state) = pg_catalog.lower(b.state)
          and pg_catalog.lower(sc.city) = pg_catalog.lower(b.city)
      )
      and public.driver_has_current_license(d.id)
      and exists (
        select 1 from public.vehicles v
        where v.driver_id = d.id
          and v.vehicle_type = b.vehicle_type
          and v.verification_status = 'approved'
          and public.vehicle_has_current_documents(v.id)
      )
      and not exists (
        select 1 from public.bookings active_trip
        where active_trip.driver_id = d.id
          and active_trip.status in ('accepted','arrived','in_progress')
      )
      and d.id <> b.customer_id
      and not exists (
        select 1 from public.notifications n
        where n.user_id = d.id
          and n.booking_id = b.id
          and n.notification_type in ('driver_new_booking_request','driver_scheduled_booking_request')
      )
  ),
  inserted as (
    insert into public.notifications(user_id, booking_id, notification_type, title, body)
    select user_id, booking_id, notification_type, title, body
    from eligible_notifications
    on conflict do nothing
    returning 1
  )
  select count(*)::integer into v_inserted from inserted;

  return v_inserted;
end;
$function$;

revoke all on function private.notify_drivers_of_scheduled_bookings_entering_dispatch_window() from public, anon, authenticated;

do $schedule$
begin
  if not exists (
    select 1 from cron.job
    where jobname = 'timovo-scheduled-booking-driver-notifications'
  ) then
    perform cron.schedule(
      'timovo-scheduled-booking-driver-notifications',
      '*/5 * * * *',
      'select private.notify_drivers_of_scheduled_bookings_entering_dispatch_window();'
    );
  end if;
end;
$schedule$;