create schema if not exists auth;
create schema if not exists private;
do $roles$
begin
  if not exists(select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
  if not exists(select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
end
$roles$;
create table auth.users(id uuid primary key);
create or replace function auth.uid()
returns uuid language sql stable
as $function$
  select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$function$;
create or replace function private.timovo_session_is_active()
returns boolean language sql stable
as $$ select true $$;

create table public.profiles(id uuid primary key,role text not null);
create table public.drivers(id uuid primary key);
create table public.admin_users(user_id uuid primary key);
create table public.service_cities(
  id uuid primary key default gen_random_uuid(),
  country text not null,state text not null,city text not null,is_active boolean not null
);
create table public.bookings(
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null,service_type text not null,pickup text not null,destination text not null,
  city text not null,vehicle_type text,customer_offer numeric,currency text not null,status text not null,
  driver_id uuid,created_at timestamptz not null default now(),state text,
  scheduled_at timestamptz,pickup_latitude double precision,pickup_longitude double precision,
  destination_latitude double precision,destination_longitude double precision,
  journey_type text not null,destination_city text,destination_state text,
  constraint bookings_service_type_check check(service_type in ('ride','express','logistics','executive','business')),
  constraint bookings_journey_type_check check(journey_type in ('local','intercity')),
  constraint bookings_status_check check(status in ('pending','accepted','arrived','in_progress','completed','cancelled')),
  constraint bookings_intercity_destination_required check (
    journey_type<>'intercity' or (
      nullif(btrim(destination_city),'') is not null and nullif(btrim(destination_state),'') is not null
      and not(lower(btrim(city))=lower(btrim(destination_city)) and lower(btrim(coalesce(state,'')))=lower(btrim(destination_state)))
    )
  )
);
grant insert on public.bookings to authenticated;
create table public.booking_parcel_specs(
  id uuid primary key default gen_random_uuid(),booking_id uuid not null unique,customer_id uuid not null,
  parcel_category text not null,parcel_description text not null,weight_kg numeric not null,
  length_cm numeric not null,width_cm numeric not null,height_cm numeric not null,
  declared_value_ngn numeric not null,is_fragile boolean not null,handling_instructions text,
  restricted_items_acknowledged boolean not null
);
create table public.booking_parcel_recipient_contacts(
  id uuid primary key default gen_random_uuid(),booking_id uuid not null unique,customer_id uuid not null,
  recipient_name text not null,recipient_phone text not null
);
create or replace function public.customer_create_motorcycle_parcel_booking(
 p_pickup text,p_destination text,p_city text,p_state text,
 p_pickup_latitude double precision,p_pickup_longitude double precision,
 p_destination_latitude double precision,p_destination_longitude double precision,
 p_scheduled_at timestamptz,p_category text,p_description text,p_weight_kg numeric,
 p_length_cm numeric,p_width_cm numeric,p_height_cm numeric,p_declared_value_ngn numeric,
 p_is_fragile boolean,p_handling_instructions text,p_restricted_items_acknowledged boolean,
 p_recipient_name text,p_recipient_phone text
) returns uuid language sql as $$ select null::uuid $$;

insert into auth.users(id) values
 ('10000000-0000-4000-8000-000000000001'),
 ('10000000-0000-4000-8000-000000000002'),
 ('10000000-0000-4000-8000-000000000003');
insert into public.profiles(id,role) values
 ('10000000-0000-4000-8000-000000000001','customer'),
 ('10000000-0000-4000-8000-000000000002','driver'),
 ('10000000-0000-4000-8000-000000000003','customer');
insert into public.drivers(id) values ('10000000-0000-4000-8000-000000000002');
insert into public.admin_users(user_id) values ('10000000-0000-4000-8000-000000000003');
insert into public.service_cities(country,state,city,is_active) values
 ('Nigeria','Ekiti','Ado-Ekiti',true),
 ('Nigeria','Lagos','Ikeja',false),
 ('Nigeria','Ondo','Akure',true);
