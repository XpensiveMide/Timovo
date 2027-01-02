\set ON_ERROR_STOP on

-- CREATE ROLE cannot run inside a transaction block, so prepare the two
-- Supabase-like API roles before beginning the rollback-only test fixture.
do $roles$
begin
  if not exists(select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
  if not exists(select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
end;
$roles$;

begin;
create schema if not exists private;
create table public.bookings (
  id uuid primary key,
  service_type text not null,
  vehicle_type text not null,
  city text not null,
  state text not null,
  status text not null default 'pending',
  driver_id uuid
);
create table private.test_service_approval (
  city text not null,
  state text not null,
  mode text not null,
  approved boolean not null,
  primary key(city,state,mode)
);

create or replace function private.timovo_service_area_dispatch_approved(
  p_city text,p_state text,p_mode text
) returns boolean
language sql stable security definer set search_path=''
as $$
  select coalesce((
    select approved from private.test_service_approval
    where lower(city)=lower(p_city)
      and lower(state)=lower(p_state)
      and mode=p_mode
  ),false);
$$;

\ir ../migrations/20270102000100_block_booking_creation_without_service_compliance.sql

do $$
begin
  begin
    insert into public.bookings(id,service_type,vehicle_type,city,state)
    values('10000000-0000-0000-0000-000000000001','ride','car','Ado-Ekiti','Ekiti');
    raise exception 'FAIL: uncleared car booking was accepted';
  exception when others then
    if sqlerrm not like 'TIMOVO is not accepting this service%' then raise; end if;
  end;

  begin
    insert into public.bookings(id,service_type,vehicle_type,city,state)
    values('10000000-0000-0000-0000-000000000002','express','motorcycle','Lagos','Lagos');
    raise exception 'FAIL: uncleared parcel booking was accepted';
  exception when others then
    if sqlerrm not like 'TIMOVO is not accepting this service%' then raise; end if;
  end;
end;
$$;

insert into private.test_service_approval values
  ('Ado-Ekiti','Ekiti','car_ride',true),
  ('Lagos','Lagos','motorcycle_parcel',true);

insert into public.bookings(id,service_type,vehicle_type,city,state)
values
 ('10000000-0000-0000-0000-000000000003','ride','car','Ado-Ekiti','Ekiti'),
 ('10000000-0000-0000-0000-000000000004','express','motorcycle','Lagos','Lagos');

do $$
begin
  if (select count(*) from public.bookings) <> 2 then
    raise exception 'FAIL: approved bookings were not accepted exactly once';
  end if;
  begin
    insert into public.bookings(id,service_type,vehicle_type,city,state)
    values('10000000-0000-0000-0000-000000000005','ride','bicycle','Ado-Ekiti','Ekiti');
    raise exception 'FAIL: unsupported service/vehicle was accepted';
  exception when others then
    if sqlerrm not like 'This TIMOVO service and vehicle combination%' then raise; end if;
  end;
end;
$$;

rollback;
