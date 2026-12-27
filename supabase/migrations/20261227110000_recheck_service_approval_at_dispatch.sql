-- Re-check the city/service approval gate at dispatch time, not only when a booking is created.
-- This closes the gap where local approval could be revoked after booking creation but before driver offers or acceptance.
create or replace function public.guard_dispatch_service_area_approval()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_booking public.bookings%rowtype;
  v_city_id uuid;
  v_service_mode text;
  v_snapshot jsonb;
begin
  if tg_table_name = 'driver_offers' then
    select * into v_booking
    from public.bookings
    where id = new.booking_id;
    if not found then
      raise exception 'This booking no longer exists';
    end if;
  elsif tg_table_name = 'bookings' then
    if old.status is not distinct from new.status
       or new.status <> 'accepted' then
      return new;
    end if;
    v_booking := new;
  else
    raise exception 'Unsupported dispatch approval guard target';
  end if;

  if pg_catalog.lower(pg_catalog.btrim(coalesce(v_booking.service_type,'')))='ride'
     and pg_catalog.lower(pg_catalog.btrim(coalesce(v_booking.vehicle_type,''))) in ('car','economy car','comfort car','executive car') then
    v_service_mode := 'car_ride';
  elsif pg_catalog.lower(pg_catalog.btrim(coalesce(v_booking.service_type,'')))='express'
     and pg_catalog.lower(pg_catalog.btrim(coalesce(v_booking.vehicle_type,'')))='motorcycle' then
    v_service_mode := 'motorcycle_parcel';
  else
    raise exception 'This dispatch service and vehicle combination is not approved';
  end if;

  select c.id into v_city_id
  from public.service_cities c
  where c.country='Nigeria'
    and c.is_active=true
    and pg_catalog.lower(pg_catalog.btrim(c.city))=pg_catalog.lower(pg_catalog.btrim(v_booking.city))
    and pg_catalog.lower(pg_catalog.btrim(c.state))=pg_catalog.lower(pg_catalog.btrim(v_booking.state))
  limit 1;

  if v_city_id is null then
    raise exception 'This dispatch area is no longer active';
  end if;

  v_snapshot := private.timovo_service_area_compliance_snapshot(v_city_id,v_service_mode);
  if coalesce((v_snapshot->>'ready')::boolean,false) is not true then
    raise exception 'Dispatch is paused because this city/service has not passed all current local approval checks';
  end if;

  return new;
end;
$function$;

revoke all on function public.guard_dispatch_service_area_approval() from public, anon, authenticated;

drop trigger if exists timovo_guard_driver_offer_service_area on public.driver_offers;
create trigger timovo_guard_driver_offer_service_area
before insert on public.driver_offers
for each row execute function public.guard_dispatch_service_area_approval();

drop trigger if exists timovo_guard_booking_acceptance_service_area on public.bookings;
create trigger timovo_guard_booking_acceptance_service_area
before update of status on public.bookings
for each row execute function public.guard_dispatch_service_area_approval();
