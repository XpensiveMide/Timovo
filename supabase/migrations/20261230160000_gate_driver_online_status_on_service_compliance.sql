-- Prevent a driver from going online unless at least one approved,
-- document-current vehicle is enabled for a compliance-cleared service mode
-- in the driver's active Nigerian operating city.
create or replace function private.guard_driver_availability_service_compliance()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if new.is_available is true and old.is_available is distinct from true then
    if not exists (
      select 1
      from public.vehicles v
      join public.service_cities s
        on s.country = 'Nigeria'
       and s.is_active = true
       and lower(btrim(s.state)) = lower(btrim(new.operating_state))
       and lower(btrim(s.city)) = lower(btrim(new.operating_city))
      where v.driver_id = new.id
        and v.verification_status = 'approved'
        and public.vehicle_has_current_documents(v.id)
        and (
          (lower(btrim(v.vehicle_type)) = 'car'
            and private.timovo_service_area_dispatch_approved(
              new.operating_city, new.operating_state, 'car_ride'
            ))
          or
          (lower(btrim(v.vehicle_type)) = 'motorcycle'
            and private.timovo_service_area_dispatch_approved(
              new.operating_city, new.operating_state, 'motorcycle_parcel'
            ))
        )
    ) then
      raise exception
        'You cannot go online until your operating city and at least one approved vehicle are cleared for the matching TIMOVO service.';
    end if;
  end if;

  return new;
end;
$function$;

drop trigger if exists guard_driver_availability_service_compliance
  on public.drivers;

create trigger guard_driver_availability_service_compliance
before update of is_available on public.drivers
for each row
execute function private.guard_driver_availability_service_compliance();
