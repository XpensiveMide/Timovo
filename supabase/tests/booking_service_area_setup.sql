create schema if not exists auth;
create schema if not exists private;
do $roles$
begin
  if not exists(select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
  if not exists(select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
end
$roles$;
create or replace function auth.uid()
returns uuid language sql stable
as $function$
  select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$function$;
create table public.service_cities(
  id uuid primary key default gen_random_uuid(),
  city text not null,
  state text not null,
  country text not null default 'Nigeria',
  is_active boolean not null default true
);
create table public.service_area_compliance(
  id uuid primary key default gen_random_uuid(),
  service_city_id uuid not null references public.service_cities(id),
  service_mode text not null,
  checks jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  unique(service_city_id,service_mode)
);
create or replace function private.timovo_service_area_compliance_snapshot(p_city_id uuid,p_service_mode text)
returns jsonb language sql stable security definer set search_path=''
as $function$
  with required(key) as (
    select unnest(array['legal_authority','local_permits','insurance_liability','driver_verification','vehicle_roadworthiness','safety_plan','emergency_response','customer_support']::text[])
  ), current_row as (
    select s.checks,s.updated_at from public.service_area_compliance s
    where s.service_city_id=p_city_id and s.service_mode=p_service_mode
  ), evaluated as (
    select r.key,coalesce(
      (c.checks->r.key->>'status') in ('approved','not_required')
      and char_length(btrim(coalesce(c.checks->r.key->>'note','')))>=10,
      false
    ) complete
    from required r left join current_row c on true
  )
  select jsonb_build_object(
    'ready',coalesce(bool_and(e.complete),false),
    'missing_checks',coalesce(jsonb_agg(e.key order by e.key) filter(where not e.complete),'[]'::jsonb),
    'updated_at',(select updated_at from current_row)
  ) from evaluated e;
$function$;
create table public.bookings(
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null,
  service_type text not null,
  pickup text not null,
  destination text not null,
  city text not null,
  state text not null,
  vehicle_type text,
  customer_offer numeric,
  scheduled_at timestamptz,
  status text not null default 'pending',
  driver_id uuid,
  vehicle_id uuid,
  agreed_fare numeric
);
create table public.driver_offers(
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id),
  driver_id uuid not null,
  offered_fare numeric not null,
  vehicle_id uuid not null
);
