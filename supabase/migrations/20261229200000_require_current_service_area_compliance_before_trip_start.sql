-- Recheck the city/service approval at the last safe boundary before a trip starts.
-- Dispatch approval can expire or be revoked after a passenger accepted an offer.
create or replace function private.timovo_guard_trip_start_service_area()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_mode text;
begin
  if old.status <> 'arrived' or new.status <> 'in_progress' then
    return new;
  end if;

  if new.service_type='ride'
     and lower(btrim(new.vehicle_type)) in ('car','economy car','comfort car','executive car') then
    v_mode:='car_ride';
  elsif new.service_type='express'
     and lower(btrim(new.vehicle_type))='motorcycle' then
    v_mode:='motorcycle_parcel';
  else
    raise exception 'This TIMOVO service and vehicle combination is not enabled for trip start';
  end if;

  if not private.timovo_service_area_dispatch_approved(new.city,new.state,v_mode) then
    raise exception 'TIMOVO service approval for this city is no longer current. Do not start the trip; contact TIMOVO support.';
  end if;

  return new;
end;
$$;

revoke all on function private.timovo_guard_trip_start_service_area()
  from public,anon,authenticated,service_role;

drop trigger if exists timovo_guard_trip_start_service_area on public.bookings;
create trigger timovo_guard_trip_start_service_area
before update of status on public.bookings
for each row
when (old.status='arrived' and new.status='in_progress')
execute function private.timovo_guard_trip_start_service_area();
