-- TIMOVO additive release slice: live driver presence and privacy-filtered discovery.
-- Built against the current production schema; does not replay or alter vehicle approvals.
-- No Realtime publication changes, financial tables, or booking writes are included.
-- Apply only after this migration passes isolated validation and an approved rollout.

create table if not exists public.driver_presence (
  driver_id uuid primary key references public.drivers(id) on delete cascade,
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  accuracy_m double precision check (accuracy_m is null or accuracy_m between 0 and 10000),
  heading_deg double precision check (heading_deg is null or heading_deg >= 0 and heading_deg < 360),
  updated_at timestamptz not null default now()
);

create index if not exists driver_presence_updated_at_idx
  on public.driver_presence (updated_at desc);

create or replace function public.set_driver_presence_updated_at()
returns trigger
language plpgsql
set search_path = pg_catalog
as $presence$
begin
  new.updated_at := pg_catalog.now();
  return new;
end;
$presence$;

revoke all on function public.set_driver_presence_updated_at() from public, anon, authenticated;

drop trigger if exists driver_presence_set_updated_at on public.driver_presence;
create trigger driver_presence_set_updated_at
before insert or update on public.driver_presence
for each row execute function public.set_driver_presence_updated_at();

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

revoke all on public.driver_presence from public, anon, authenticated;
grant select, insert, update, delete on public.driver_presence to authenticated;

create or replace function public.customer_find_nearby_drivers(
  p_latitude double precision,
  p_longitude double precision,
  p_radius_m integer default 5000,
  p_state text default null,
  p_city text default null
)
returns table (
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
set search_path = pg_catalog, public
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
        and public.vehicle_has_current_documents(vv.id)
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
        select 1
        from public.service_cities sc
        where sc.is_active = true
          and sc.country = 'Nigeria'
          and lower(sc.state) = lower(d.operating_state)
          and lower(sc.city) = lower(d.operating_city)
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
    and e.distance_m <= p_radius_m
  order by e.distance_m asc
  limit 30;
$$;

revoke all on function public.customer_find_nearby_drivers(double precision, double precision, integer, text, text) from public, anon;
grant execute on function public.customer_find_nearby_drivers(double precision, double precision, integer, text, text) to authenticated;

-- Only publish route-specific guidance when at least ten completed comparable trips exist.
create or replace function public.customer_get_fair_fare_guide(
  p_pickup text,
  p_destination text,
  p_city text,
  p_state text,
  p_service_type text,
  p_vehicle_type text
)
returns table (
  available boolean,
  sample_count integer,
  lower_fare numeric,
  typical_fare numeric,
  upper_fare numeric,
  currency text,
  sample_window_days integer
)
language sql
stable
security definer
set search_path = pg_catalog, public
as $$
  with comparable as (
    select b.agreed_fare
    from public.bookings b
    where b.status = 'completed'
      and b.agreed_fare is not null
      and b.currency = 'NGN'
      and b.trip_completed_at >= pg_catalog.now() - interval '90 days'
      and lower(regexp_replace(trim(b.pickup), '[[:space:]]+', ' ', 'g')) =
          lower(regexp_replace(trim(p_pickup), '[[:space:]]+', ' ', 'g'))
      and lower(regexp_replace(trim(b.destination), '[[:space:]]+', ' ', 'g')) =
          lower(regexp_replace(trim(p_destination), '[[:space:]]+', ' ', 'g'))
      and lower(b.city) = lower(p_city)
      and lower(coalesce(b.state, '')) = lower(coalesce(p_state, ''))
      and b.service_type = p_service_type
      and lower(coalesce(b.vehicle_type, '')) = lower(coalesce(p_vehicle_type, ''))
  ), stats as (
    select count(*)::integer as n,
      percentile_cont(0.25) within group (order by agreed_fare) as q1,
      percentile_cont(0.50) within group (order by agreed_fare) as med,
      percentile_cont(0.75) within group (order by agreed_fare) as q3
    from comparable
  )
  select
    (s.n >= 10 and auth.uid() is not null and exists (
      select 1 from public.profiles p where p.id = auth.uid() and p.role = 'customer'
    )) as available,
    s.n,
    case when s.n >= 10 then round(s.q1::numeric, 2) else null end,
    case when s.n >= 10 then round(s.med::numeric, 2) else null end,
    case when s.n >= 10 then round(s.q3::numeric, 2) else null end,
    'NGN'::text,
    90
  from stats s
  where auth.uid() is not null
    and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'customer');
$$;

revoke all on function public.customer_get_fair_fare_guide(text, text, text, text, text, text) from public, anon;
grant execute on function public.customer_get_fair_fare_guide(text, text, text, text, text, text) to authenticated;

comment on table public.driver_presence is
  'Short-lived driver location records; only the owning driver may access their row directly.';
comment on function public.customer_find_nearby_drivers(double precision, double precision, integer, text, text) is
  'Returns privacy-filtered nearby approved drivers to authenticated passengers; no phone, plate, or stable driver identifier.';
comment on function public.customer_get_fair_fare_guide(text, text, text, text, text, text) is
  'Returns aggregate route fare quartiles only after ten completed comparable trips in the prior 90 days.';
