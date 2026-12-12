-- TIMOVO live nearby-driver discovery (staged; do not apply to production until reviewed).
-- Drivers publish a short-lived location only while approved and available.
-- Passengers never receive direct table access; they call the privacy-filtered RPC.

create table if not exists public.driver_presence (
  driver_id uuid primary key references public.drivers(id) on delete cascade,
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  accuracy_m double precision,
  heading_deg double precision,
  updated_at timestamptz not null default now()
);

create index if not exists driver_presence_updated_at_idx
  on public.driver_presence (updated_at desc);

alter table public.driver_presence enable row level security;

drop policy if exists "Drivers manage their own live presence" on public.driver_presence;
create policy "Drivers manage their own live presence"
  on public.driver_presence
  for all
  to authenticated
  using (driver_id = (select auth.uid()))
  with check (
    driver_id = (select auth.uid())
    and exists (
      select 1
      from public.drivers d
      where d.id = (select auth.uid())
        and d.verification_status = 'approved'
        and d.is_available = true
    )
  );

revoke all on public.driver_presence from anon, authenticated;
grant select, insert, update, delete on public.driver_presence to authenticated;

create or replace function public.customer_find_nearby_drivers(
  p_latitude double precision,
  p_longitude double precision,
  p_radius_m integer default 5000,
  p_state text default null,
  p_city text default null
)
returns table (
  driver_id uuid,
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
set search_path = public, pg_temp
as $$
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
      order by vv.verified_at desc nulls last, vv.created_at desc
      limit 1
    ) v on true
    where d.verification_status = 'approved'
      and d.is_available = true
      and dp.updated_at >= now() - interval '90 seconds'
      and (p_state is null or lower(d.operating_state) = lower(p_state))
      and (p_city is null or lower(d.operating_city) = lower(p_city))
      and exists (
        select 1
        from public.service_cities sc
        where sc.is_active = true
          and sc.country = 'Nigeria'
          and lower(sc.state) = lower(d.operating_state)
          and lower(sc.city) = lower(d.operating_city)
      )
  )
  select
    e.driver_id,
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
        and passenger_profile.role = 'passenger'
    )
    and p_latitude between -90 and 90
    and p_longitude between -180 and 180
    and p_radius_m between 500 and 15000
    and e.distance_m <= p_radius_m
  order by e.distance_m asc
  limit 30;
$$;

revoke all on function public.customer_find_nearby_drivers(double precision, double precision, integer, text, text) from public, anon;
grant execute on function public.customer_find_nearby_drivers(double precision, double precision, integer, text, text) to authenticated;
