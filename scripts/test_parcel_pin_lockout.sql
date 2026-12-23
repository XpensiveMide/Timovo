\set ON_ERROR_STOP on
create extension if not exists pgcrypto;
create schema if not exists auth;
create schema if not exists private;

create or replace function auth.uid()
returns uuid language sql stable
as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;

create or replace function private.timovo_session_is_active()
returns boolean language sql stable
as $$ select true $$;

create table public.drivers (
 id uuid primary key,
 verification_status text not null
);
create table public.bookings (
 id uuid primary key,
 driver_id uuid not null,
 service_type text not null,
 vehicle_type text not null
);
create table private.parcel_delivery_state (
 booking_id uuid primary key,
 customer_id uuid not null,
 driver_id uuid,
 delivery_pin text not null,
 delivery_status text not null,
 pin_attempts integer not null default 0,
 picked_up_at timestamptz,
 in_transit_at timestamptz,
 delivered_at timestamptz,
 updated_at timestamptz not null default now()
);
create table private.parcel_delivery_events (
 id bigint generated always as identity primary key,
 booking_id uuid not null,
 actor_id uuid not null,
 event_type text not null,
 created_at timestamptz not null default now()
);

\i supabase/migrations/20261223083300_persist_parcel_delivery_pin_attempts.sql

insert into public.drivers(id,verification_status)
values ('11111111-1111-4111-8111-111111111111','approved');

insert into public.bookings(id,driver_id,service_type,vehicle_type)
values
 ('22222222-2222-4222-8222-222222222222','11111111-1111-4111-8111-111111111111','express','Motorcycle'),
 ('33333333-3333-4333-8333-333333333333','11111111-1111-4111-8111-111111111111','express','Motorcycle');

insert into private.parcel_delivery_state(
 booking_id,customer_id,driver_id,delivery_pin,delivery_status
) values
 ('22222222-2222-4222-8222-222222222222','44444444-4444-4444-8444-444444444444','11111111-1111-4111-8111-111111111111','123456','picked_up'),
 ('33333333-3333-4333-8333-333333333333','44444444-4444-4444-8444-444444444444','11111111-1111-4111-8111-111111111111','654321','in_transit');

select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);

do $$
declare
 v_result jsonb;
 v_attempts integer;
 v_expected integer;
begin
 for i in 1..5 loop
  v_result:=public.driver_update_parcel_delivery(
   '22222222-2222-4222-8222-222222222222','delivered','999999'
  );
  v_expected:=5-i;
  if v_result->>'ok'<>'false'
   or v_result->>'code'<>'PIN_MISMATCH'
   or (v_result->>'attemptsRemaining')::integer<>v_expected then
   raise exception 'Unexpected wrong-PIN response on attempt %: %',i,v_result;
  end if;
 end loop;

 select pin_attempts into v_attempts
 from private.parcel_delivery_state
 where booking_id='22222222-2222-4222-8222-222222222222';
 if v_attempts<>5 then
  raise exception 'Failed PIN attempts did not persist: expected 5, got %',v_attempts;
 end if;

 v_result:=public.driver_update_parcel_delivery(
  '22222222-2222-4222-8222-222222222222','delivered','123456'
 );
 if v_result->>'code'<>'PIN_LOCKED' or v_result->>'ok'<>'false' then
  raise exception 'A correct PIN bypassed the five-attempt lockout: %',v_result;
 end if;

 select pin_attempts into v_attempts
 from private.parcel_delivery_state
 where booking_id='22222222-2222-4222-8222-222222222222';
 if v_attempts<>5 then
  raise exception 'Locked attempt counter changed unexpectedly: %',v_attempts;
 end if;

 v_result:=public.driver_update_parcel_delivery(
  '33333333-3333-4333-8333-333333333333','delivered','654321'
 );
 if v_result->>'ok'<>'true' or v_result->>'status'<>'delivered' then
  raise exception 'Correct recipient PIN did not complete delivery: %',v_result;
 end if;

 if not exists(
  select 1 from private.parcel_delivery_state
  where booking_id='33333333-3333-4333-8333-333333333333'
   and delivery_status='delivered' and delivery_pin='******'
 ) then
  raise exception 'Successful delivery did not mask the stored PIN';
 end if;
end
$$;

select 'parcel PIN lockout integration test passed' as result;
