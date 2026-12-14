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
  location_updated_at timestamptz
)
language sql
stable
security definer
set search_path = 'pg_catalog', 'public'
as $function$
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
    and p_vehicle_category in ('motorcycle','car','van','truck')
    and e.distance_m <= p_radius_m
  order by e.distance_m asc, e.driver_id asc
  limit 30;
$function$;