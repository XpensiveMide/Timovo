-- Focused PostgreSQL fixture for scheduled-booking dispatch rules.
-- This intentionally models only the tables/functions touched by migration 003.
-- It is not a full Supabase schema or migration-chain integration test.

do $$ begin create role anon nologin; exception when duplicate_object then null; end $$;
do $$ begin create role authenticated nologin; exception when duplicate_object then null; end $$;

create schema if not exists auth;
create or replace function auth.uid()
returns uuid language sql stable
as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
grant usage on schema auth to authenticated;
grant execute on function auth.uid() to authenticated;

create table public.service_cities (
  id uuid primary key,
  city text not null,
  state text not null,
  country text not null,
  is_active boolean not null default false
);
create table public.drivers (
  id uuid primary key,
  verification_status text not null,
  is_available boolean not null default false,
  operating_state text,
  operating_city text,
  licence_current boolean not null default true
);
create table public.vehicles (
  id uuid primary key,
  driver_id uuid not null references public.drivers(id),
  vehicle_type text not null,
  verification_status text not null,
  documents_current boolean not null default true
);
create table public.bookings (
  id uuid primary key,
  customer_id uuid not null,
  driver_id uuid,
  vehicle_id uuid,
  state text not null,
  city text not null,
  vehicle_type text not null,
  status text not null default 'pending',
  scheduled_at timestamptz,
  customer_offer numeric,
  agreed_fare numeric
);
create table public.driver_offers (
  id uuid primary key,
  booking_id uuid not null references public.bookings(id),
  driver_id uuid not null references public.drivers(id),
  vehicle_id uuid references public.vehicles(id),
  offered_fare numeric not null,
  status text not null default 'pending'
);

create or replace function public.driver_has_current_license(p_driver_id uuid)
returns boolean language sql stable set search_path=''
as $$ select coalesce((select d.licence_current from public.drivers d where d.id=p_driver_id),false) $$;
create or replace function public.vehicle_has_current_documents(p_vehicle_id uuid)
returns boolean language sql stable set search_path=''
as $$ select coalesce((select v.documents_current from public.vehicles v where v.id=p_vehicle_id),false) $$;

alter table public.bookings enable row level security;
grant select, insert, update on public.bookings to authenticated;
grant insert, select on public.driver_offers to authenticated;
grant select on public.drivers, public.vehicles, public.service_cities to authenticated;

-- Existing trigger bindings in the live schema are represented explicitly.
create trigger fixture_validate_new_booking
before insert on public.bookings
for each row execute function public.validate_new_booking();
create trigger fixture_validate_driver_offer
before insert on public.driver_offers
for each row execute function public.validate_driver_offer();

insert into public.service_cities(id,city,state,country,is_active) values
 ('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','Igbara-Odo','Ekiti','Nigeria',true),
 ('ffffffff-ffff-4fff-8fff-ffffffffffff','Inactive Town','Ekiti','Nigeria',false);

insert into public.drivers(id,verification_status,is_available,operating_state,operating_city,licence_current) values
 ('11111111-1111-4111-8111-111111111111','approved',true,'Ekiti','Igbara-Odo',true),
 ('22222222-2222-4222-8222-222222222222','approved',true,'Ekiti','Igbara-Odo',true);

insert into public.vehicles(id,driver_id,vehicle_type,verification_status,documents_current) values
 ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','car','approved',true),
 ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','22222222-2222-4222-8222-222222222222','car','approved',true),
 ('cccccccc-cccc-4ccc-8ccc-cccccccccccc','11111111-1111-4111-8111-111111111111','motorcycle','approved',true);
