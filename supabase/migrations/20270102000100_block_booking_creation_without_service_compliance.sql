-- Do not accept passenger bookings in a city/service mode that has not
-- completed its local legal, permit, insurance, safety and support evidence.
-- Dispatch checks remain in place as independent defence-in-depth controls.

create or replace function private.timovo_guard_booking_creation_service_area()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_mode text;
begin
  if new.status <> 'pending' or new.driver_id is not null then
    return new;
  end if;

  if new.service_type = 'ride'
     and lower(btrim(coalesce(new.vehicle_type, ''))) in
       ('car', 'economy car', 'comfort car', 'executive car') then
    v_mode := 'car_ride';
  elsif new.service_type = 'express'
     and lower(btrim(coalesce(new.vehicle_type, ''))) = 'motorcycle' then
    v_mode := 'motorcycle_parcel';
  else
    raise exception
      'This TIMOVO service and vehicle combination is not enabled for booking';
  end if;

  if not private.timovo_service_area_dispatch_approved(
    new.city, new.state, v_mode
  ) then
    raise exception
      'TIMOVO is not accepting this service in this city yet. Local legal, permit, insurance, safety and support approvals must be verified first.';
  end if;

  return new;
end;
$function$;

revoke all on function private.timovo_guard_booking_creation_service_area()
  from public, anon, authenticated;

drop trigger if exists timovo_guard_booking_creation_service_area
  on public.bookings;

create trigger timovo_guard_booking_creation_service_area
before insert on public.bookings
for each row
execute function private.timovo_guard_booking_creation_service_area();
