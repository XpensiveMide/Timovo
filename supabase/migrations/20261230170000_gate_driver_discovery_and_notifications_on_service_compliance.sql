create or replace function public.customer_find_nearby_drivers(
  p_latitude double precision,
  p_longitude double precision,
  p_radius_m integer,
  p_state text,
  p_city text,
  p_vehicle_category text
)
returns table(
  driver_name text,
  avatar_url text,
  approximate_latitude double precision,
  approximate_longitude double precision,
  distance_m integer,
  vehicle_type text,
  vehicle_make text,
  vehicle_model text,
  vehicle_color text,
  location_updated_at timestamp with time zone
)
language plpgsql
stable
security definer
set search_path to ''
as $function$
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode = '42501';
  end if;

  return query
  with eligible as (
    select
      d.id as driver_id,
      p.full_name as driver_name,
      p.avatar_url,
      dp.latitude,
      dp.longitude,
      dp.updated_at,
      v.vehicle_type,
      v.make,
      v.model,
      v.color,
      (6371000 * 2 * asin(sqrt(
        power(sin(radians(dp.latitude - p_latitude) / 2), 2)
        + cos(radians(p_latitude)) * cos(radians(dp.latitude))
        * power(sin(radians(dp.longitude - p_longitude) / 2), 2)
      ))) as distance_m
    from public.driver_presence dp
    join public.drivers d on d.id = dp.driver_id
    join public.profiles p on p.id = d.id
    join lateral (
      select vv.vehicle_type, vv.make, vv.model, vv.color
      from public.vehicles vv
      where vv.driver_id = d.id
        and vv.verification_status = 'approved'
        and public.vehicle_has_current_documents(vv.id)
        and vv.vehicle_type = p_vehicle_category
      order by vv.verified_at desc nulls last, vv.created_at desc
      limit 1
    ) v on true
    where d.verification_status = 'approved'
      and public.driver_has_current_license(d.id)
      and d.is_available = true
      and dp.updated_at >= pg_catalog.now() - interval '90 seconds'
      and (p_state is null or lower(d.operating_state) = lower(p_state))
      and (p_city is null or lower(d.operating_city) = lower(p_city))
      and exists (
        select 1 from public.service_cities sc
        where sc.is_active = true
          and sc.country = 'Nigeria'
          and lower(sc.state) = lower(d.operating_state)
          and lower(sc.city) = lower(d.operating_city)
      )
      and (
        (lower(btrim(p_vehicle_category)) = 'car'
          and private.timovo_service_area_dispatch_approved(
            d.operating_city, d.operating_state, 'car_ride'
          ))
        or
        (lower(btrim(p_vehicle_category)) = 'motorcycle'
          and private.timovo_service_area_dispatch_approved(
            d.operating_city, d.operating_state, 'motorcycle_parcel'
          ))
      )
      and not exists (
        select 1 from public.bookings b
        where b.driver_id = d.id
          and b.status in ('accepted','arrived','in_progress')
      )
  )
  select
    e.driver_name,
    e.avatar_url,
    round(e.latitude::numeric, 3)::double precision,
    round(e.longitude::numeric, 3)::double precision,
    round(e.distance_m)::integer,
    e.vehicle_type,
    e.make,
    e.model,
    e.color,
    e.updated_at
  from eligible e
  where auth.uid() is not null
    and exists (
      select 1 from public.profiles passenger_profile
      where passenger_profile.id = auth.uid()
        and passenger_profile.role = 'customer'
    )
    and p_latitude between -90 and 90
    and p_longitude between -180 and 180
    and p_radius_m between 500 and 15000
    and p_vehicle_category in ('motorcycle','car')
    and e.distance_m <= p_radius_m
  order by e.distance_m asc, e.driver_id asc
  limit 30;
end;
$function$;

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
