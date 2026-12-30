\set ON_ERROR_STOP on

-- Disposable PostgreSQL fixture for the exact driver-offer compliance trigger.
-- It uses synthetic schema/data and does not connect to hosted Supabase.

create schema if not exists private;

drop table if exists public.driver_offers cascade;
drop table if exists public.bookings cascade;
drop table if exists private.test_service_compliance cascade;
drop function if exists private.timovo_service_area_dispatch_approved(text,text,text);

create table private.test_service_compliance (
  city text not null,
  state text not null,
  service_mode text not null,
  approved boolean not null default false,
  primary key (city,state,service_mode)
);

create or replace function private.timovo_service_area_dispatch_approved(
  p_city text, p_state text, p_service_mode text
)
returns boolean
language sql
stable
set search_path = ''
as $function$
  select exists (
    select 1
    from private.test_service_compliance c
    where lower(btrim(c.city)) = lower(btrim(p_city))
      and lower(btrim(c.state)) = lower(btrim(p_state))
      and c.service_mode = p_service_mode
      and c.approved is true
  );
$function$;

create table public.bookings (
  id uuid primary key,
  city text not null,
  state text not null,
  vehicle_type text not null,
  service_type text not null
);

create table public.driver_offers (
  id bigint generated always as identity primary key,
  booking_id uuid not null references public.bookings(id),
  vehicle_id uuid not null,
  status text not null default 'pending'
);

insert into public.bookings(id,city,state,vehicle_type,service_type) values
 ('00000000-0000-4000-8000-000000000001','Ado-Ekiti','Ekiti','Car','ride'),
 ('00000000-0000-4000-8000-000000000002','Akure','Ondo','Motorcycle','express'),
 ('00000000-0000-4000-8000-000000000003','Lagos','Lagos','Van','ride'),
 ('00000000-0000-4000-8000-000000000004','Ikeja','Lagos','Car','ride'),
 ('00000000-0000-4000-8000-000000000005','Ado-Ekiti','Ekiti','Motorcycle','ride'),
 ('00000000-0000-4000-8000-000000000006','Akure','Ondo','Car','express');

\ir ../migrations/20261230180000_gate_driver_offers_on_service_compliance.sql
\ir ../migrations/20261231220000_require_exact_service_vehicle_pair_for_driver_offers.sql

do $test$
declare
  v_vehicle uuid := '10000000-0000-4000-8000-000000000001';
  v_error text;
begin
  -- No compliance evidence: car offers must fail closed.
  begin
    insert into public.driver_offers(booking_id,vehicle_id)
    values ('00000000-0000-4000-8000-000000000001',v_vehicle);
    raise exception 'Expected unapproved car offer to be rejected';
  exception when raise_exception then
    get stacked diagnostics v_error = message_text;
    if v_error not like 'Driver offers are not available until this city%' then
      raise;
    end if;
  end;

  insert into private.test_service_compliance values ('Ado-Ekiti','Ekiti','car_ride',true);
  insert into public.driver_offers(booking_id,vehicle_id)
  values ('00000000-0000-4000-8000-000000000001',v_vehicle);

  -- Motorcycle parcel offers have an independent service-mode gate.
  begin
    insert into public.driver_offers(booking_id,vehicle_id)
    values ('00000000-0000-4000-8000-000000000002',
      '10000000-0000-4000-8000-000000000002');
    raise exception 'Expected unapproved motorcycle offer to be rejected';
  exception when raise_exception then
    get stacked diagnostics v_error = message_text;
    if v_error not like 'Driver offers are not available until this city%' then
      raise;
    end if;
  end;

  insert into private.test_service_compliance values
    ('Akure','Ondo','motorcycle_parcel',true),
    ('Ado-Ekiti','Ekiti','motorcycle_parcel',true),
    ('Akure','Ondo','car_ride',true);
  insert into public.driver_offers(booking_id,vehicle_id)
  values ('00000000-0000-4000-8000-000000000002',
    '10000000-0000-4000-8000-000000000002');

  -- Unsupported service/vehicle combinations must never receive offers.
  begin
    insert into public.driver_offers(booking_id,vehicle_id)
    values ('00000000-0000-4000-8000-000000000003',
      '10000000-0000-4000-8000-000000000003');
    raise exception 'Expected unsupported vehicle offer to be rejected';
  exception when raise_exception then
    get stacked diagnostics v_error = message_text;
    if v_error <> 'This TIMOVO service and vehicle combination is not enabled for driver offers' then
      raise;
    end if;
  end;

  -- A ride booking cannot use a motorcycle even when motorcycle-parcel compliance exists.
  begin
    insert into public.driver_offers(booking_id,vehicle_id)
    values ('00000000-0000-4000-8000-000000000005',
      '10000000-0000-4000-8000-000000000005');
    raise exception 'Expected ride/motorcycle mismatch to be rejected';
  exception when raise_exception then
    get stacked diagnostics v_error = message_text;
    if v_error <> 'This TIMOVO service and vehicle combination is not enabled for driver offers' then
      raise;
    end if;
  end;

  -- An express booking cannot use a car even when car-ride compliance exists.
  begin
    insert into public.driver_offers(booking_id,vehicle_id)
    values ('00000000-0000-4000-8000-000000000006',
      '10000000-0000-4000-8000-000000000006');
    raise exception 'Expected express/car mismatch to be rejected';
  exception when raise_exception then
    get stacked diagnostics v_error = message_text;
    if v_error <> 'This TIMOVO service and vehicle combination is not enabled for driver offers' then
      raise;
    end if;
  end;

  -- Changing an offer to a different, non-compliant booking must be rechecked.
  begin
    update public.driver_offers
       set booking_id = '00000000-0000-4000-8000-000000000004'
     where booking_id = '00000000-0000-4000-8000-000000000001';
    raise exception 'Expected offer reassignment to an unapproved city to be rejected';
  exception when raise_exception then
    get stacked diagnostics v_error = message_text;
    if v_error not like 'Driver offers are not available until this city%' then
      raise;
    end if;
  end;

  if (select count(*) from public.driver_offers) <> 2 then
    raise exception 'Unexpected offer rows after compliance tests';
  end if;
end;
$test$;

select 'driver-offer service compliance trigger fixture passed' as result;
