-- Nearby-driver discovery is intentionally not redefined in this migration until its exact deployed signature and implementation can be matched. The existing booking-assignment and driver-offer guards remain the enforcement points for assignment/offer creation.

create or replace function public.notify_dispatch_ready_drivers_of_new_booking()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_vehicle_category text;
  v_service_mode text;
begin
  v_vehicle_category := case pg_catalog.lower(pg_catalog.btrim(coalesce(new.vehicle_type, '')))
    when 'motorcycle' then 'motorcycle'
    when 'car' then 'car'
    when 'economy car' then 'car'
    when 'comfort car' then 'car'
    when 'executive car' then 'car'
    else null
  end;

  v_service_mode := case v_vehicle_category
    when 'motorcycle' then 'motorcycle_parcel'
    when 'car' then 'car_ride'
    else null
  end;

  if new.status is distinct from 'pending'
     or new.customer_id is null
     or new.state is null
     or new.city is null
     or v_vehicle_category is null
     or v_service_mode is null then
    return new;
  end if;

  if not private.timovo_service_area_dispatch_approved(
    new.city, new.state, v_service_mode
  ) then
    return new;
  end if;

  if new.scheduled_at is not null
     and (new.scheduled_at < pg_catalog.now()
       or new.scheduled_at > pg_catalog.now() + interval '30 minutes') then
    return new;
  end if;

  begin
    insert into public.notifications(
      user_id, booking_id, notification_type, title, body
    )
    select distinct
      d.id,
      new.id,
      'driver_new_booking_request',
      'New trip request in your area',
      'A passenger has requested a ' || v_vehicle_category || ' in ' ||
        new.city || ', ' || new.state ||
        '. Open Available booking requests to review the journey and send a fare offer.'
    from public.drivers d
    join public.driver_presence dp
      on dp.driver_id = d.id
     and dp.updated_at >= pg_catalog.now() - interval '90 seconds'
     and dp.latitude between -90 and 90
     and dp.longitude between -180 and 180
    where d.verification_status = 'approved'
      and d.is_available is true
      and public.driver_has_current_license(d.id)
      and pg_catalog.lower(d.operating_state) = pg_catalog.lower(new.state)
      and pg_catalog.lower(d.operating_city) = pg_catalog.lower(new.city)
      and exists (
        select 1
        from public.vehicles v
        where v.driver_id = d.id
          and v.vehicle_type = v_vehicle_category
          and v.verification_status = 'approved'
          and public.vehicle_has_current_documents(v.id)
      )
      and not exists (
        select 1
        from public.bookings active_trip
        where active_trip.driver_id = d.id
          and active_trip.status in ('accepted','arrived','in_progress')
      )
      and d.id <> new.customer_id;
  exception when others then
    raise warning 'TIMOVO driver booking notifications could not be saved for booking %', new.id;
  end;

  return new;
end;
$function$;
