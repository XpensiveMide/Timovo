-- Enforce approved city + service-mode evidence at the actual dispatch boundary.
-- Passenger requests can still be recorded, but no driver offer or assignment can
-- proceed until all eight city/service compliance checks have verified evidence.
create or replace function private.timovo_service_area_dispatch_approved(
  p_city text,
  p_state text,
  p_service_mode text
) returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.service_cities c
    where c.country='Nigeria'
      and c.is_active=true
      and lower(btrim(c.city))=lower(btrim(p_city))
      and lower(btrim(c.state))=lower(btrim(p_state))
      and coalesce(
        (private.timovo_service_area_compliance_snapshot(c.id,p_service_mode)->>'ready')::boolean,
        false
      )
  );
$$;

revoke all on function private.timovo_service_area_dispatch_approved(text,text,text)
  from public,anon,authenticated;

create or replace function private.timovo_guard_driver_offer_service_area()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_booking public.bookings%rowtype;
  v_mode text;
begin
  select * into v_booking
  from public.bookings
  where id=new.booking_id
  for share;

  if not found or v_booking.status<>'pending' or v_booking.driver_id is not null then
    raise exception 'This booking is no longer available for dispatch';
  end if;

  if v_booking.service_type='ride'
     and lower(btrim(v_booking.vehicle_type)) in ('car','economy car','comfort car','executive car') then
    v_mode:='car_ride';
  elsif v_booking.service_type='express'
     and lower(btrim(v_booking.vehicle_type))='motorcycle' then
    v_mode:='motorcycle_parcel';
  else
    raise exception 'This TIMOVO service and vehicle combination is not enabled for dispatch';
  end if;

  if not private.timovo_service_area_dispatch_approved(v_booking.city,v_booking.state,v_mode) then
    raise exception 'TIMOVO has not approved this service in this city yet. Dispatch is paused until all local legal, permit, insurance, safety and support evidence is verified.';
  end if;

  return new;
end;
$$;

revoke all on function private.timovo_guard_driver_offer_service_area()
  from public,anon,authenticated;

create or replace function private.timovo_guard_booking_assignment_service_area()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_mode text;
begin
  -- Only gate the first assignment. Do not strand a trip already in progress
  -- if an administrator later changes a compliance record.
  if old.driver_id is not null or new.driver_id is null then
    return new;
  end if;

  if new.service_type='ride'
     and lower(btrim(new.vehicle_type)) in ('car','economy car','comfort car','executive car') then
    v_mode:='car_ride';
  elsif new.service_type='express'
     and lower(btrim(new.vehicle_type))='motorcycle' then
    v_mode:='motorcycle_parcel';
  else
    raise exception 'This TIMOVO service and vehicle combination is not enabled for dispatch';
  end if;

  if not private.timovo_service_area_dispatch_approved(new.city,new.state,v_mode) then
    raise exception 'TIMOVO cannot assign a driver here yet. The city and service must have verified local approvals before dispatch.';
  end if;

  return new;
end;
$$;

revoke all on function private.timovo_guard_booking_assignment_service_area()
  from public,anon,authenticated;

drop trigger if exists timovo_guard_driver_offer_service_area on public.driver_offers;
create trigger timovo_guard_driver_offer_service_area
before insert on public.driver_offers
for each row execute function private.timovo_guard_driver_offer_service_area();

drop trigger if exists timovo_guard_booking_assignment_service_area on public.bookings;
create trigger timovo_guard_booking_assignment_service_area
before update of driver_id,vehicle_id,status on public.bookings
for each row
when (old.driver_id is null and new.driver_id is not null)
execute function private.timovo_guard_booking_assignment_service_area();
