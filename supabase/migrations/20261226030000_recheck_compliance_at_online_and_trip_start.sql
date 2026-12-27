-- Recheck city/service compliance when drivers go online and immediately
-- before a trip starts. A trip already in progress is never interrupted.
begin;

create or replace function private.timovo_driver_has_compliant_online_service(
  p_driver_id uuid,p_city text,p_state text
) returns boolean
language sql stable security definer set search_path=''
as $$
  select exists (
    select 1
    from public.service_cities c
    join public.vehicles v on v.driver_id=p_driver_id
    where c.country='Nigeria' and c.is_active=true
      and lower(btrim(c.city))=lower(btrim(p_city))
      and lower(btrim(c.state))=lower(btrim(p_state))
      and v.verification_status='approved'
      and public.vehicle_has_current_documents(v.id)
      and public.driver_has_current_license(p_driver_id)
      and (
        (lower(btrim(v.vehicle_type))='car'
          and private.timovo_service_area_dispatch_approved(c.city,c.state,'car_ride'))
        or
        (lower(btrim(v.vehicle_type))='motorcycle'
          and private.timovo_service_area_dispatch_approved(c.city,c.state,'motorcycle_parcel'))
      )
  );
$$;
revoke all on function private.timovo_driver_has_compliant_online_service(uuid,text,text)
  from public,anon,authenticated;

create or replace function private.timovo_guard_driver_online_compliance()
returns trigger
language plpgsql security definer set search_path=''
as $$
begin
  if new.is_available is true and (
    old.is_available is distinct from true
    or new.operating_city is distinct from old.operating_city
    or new.operating_state is distinct from old.operating_state
    or new.verification_status is distinct from old.verification_status
  ) then
    if new.verification_status is distinct from 'approved'
       or not private.timovo_driver_has_compliant_online_service(
         new.id,new.operating_city,new.operating_state
       ) then
      raise exception 'You cannot go online until your driver, vehicle and city/service compliance are current and verified.';
    end if;
  end if;
  return new;
end $$;
revoke all on function private.timovo_guard_driver_online_compliance()
  from public,anon,authenticated,service_role;

drop trigger if exists timovo_guard_driver_online_compliance on public.drivers;
create trigger timovo_guard_driver_online_compliance
before update of is_available,operating_city,operating_state,verification_status
on public.drivers
for each row execute function private.timovo_guard_driver_online_compliance();

create or replace function private.timovo_guard_trip_start_service_area()
returns trigger
language plpgsql security definer set search_path=''
as $$
declare
  v_mode text;
begin
  if old.status<>'arrived' or new.status<>'in_progress' then return new; end if;

  if new.service_type='ride'
     and lower(btrim(new.vehicle_type)) in ('car','economy car','comfort car','executive car') then
    v_mode:='car_ride';
  elsif new.service_type='express'
     and lower(btrim(new.vehicle_type))='motorcycle' then
    v_mode:='motorcycle_parcel';
  else
    raise exception 'This TIMOVO service and vehicle combination is not enabled to start';
  end if;

  if not private.timovo_service_area_dispatch_approved(new.city,new.state,v_mode) then
    raise exception 'Trip start blocked: current legal, permit, insurance, safety and support evidence for this city and service has not been verified.';
  end if;
  return new;
end $$;
revoke all on function private.timovo_guard_trip_start_service_area()
  from public,anon,authenticated,service_role;

drop trigger if exists timovo_guard_trip_start_service_area on public.bookings;
create trigger timovo_guard_trip_start_service_area
before update of status on public.bookings
for each row
when (old.status='arrived' and new.status='in_progress')
execute function private.timovo_guard_trip_start_service_area();

commit;
