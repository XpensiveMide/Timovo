-- Stop unsupported or non-compliant service offers before they reach
-- the passenger. The booking-assignment trigger remains the final safeguard.

create or replace function private.guard_driver_offer_service_compliance()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_booking public.bookings%rowtype;
  v_service_mode text;
  v_vehicle_category text;
begin
  if tg_op = 'UPDATE'
     and new.booking_id is not distinct from old.booking_id
     and new.vehicle_id is not distinct from old.vehicle_id then
    return new;
  end if;

  select * into v_booking
  from public.bookings b
  where b.id = new.booking_id;

  if not found then
    raise exception 'This booking is no longer available for a driver offer';
  end if;

  v_vehicle_category := case lower(btrim(coalesce(v_booking.vehicle_type, '')))
    when 'motorcycle' then 'motorcycle'
    when 'car' then 'car'
    when 'economy car' then 'car'
    when 'comfort car' then 'car'
    when 'executive car' then 'car'
    else null
  end;

  v_service_mode := case v_vehicle_category
    when 'motorcycle' then 'motorcycle_parcel'
    when 'car' then 'car_ride'
    else null
  end;

  if v_service_mode is null then
    raise exception 'This TIMOVO service and vehicle combination is not enabled for driver offers';
  end if;

  if not private.timovo_service_area_dispatch_approved(
    v_booking.city, v_booking.state, v_service_mode
  ) then
    raise exception 'Driver offers are not available until this city and service have completed TIMOVO compliance approval';
  end if;

  return new;
end;
$function$;

drop trigger if exists guard_driver_offer_service_compliance
  on public.driver_offers;

create trigger guard_driver_offer_service_compliance
before insert or update on public.driver_offers
for each row
execute function private.guard_driver_offer_service_compliance();
