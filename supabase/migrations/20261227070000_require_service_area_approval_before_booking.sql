-- Do not accept a booking unless the selected service is approved in that exact city.
-- Only the currently supported pilot combinations are accepted: car rides and motorcycle parcels.
create or replace function public.customer_get_service_area_availability(
  p_city text,
  p_state text,
  p_service_mode text
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_city_id uuid;
  v_snapshot jsonb;
begin
  if p_service_mode not in ('car_ride','motorcycle_parcel') then
    return jsonb_build_object('ready',false,'reason','unsupported_service_mode','missing_checks','[]'::jsonb);
  end if;

  select c.id into v_city_id
  from public.service_cities c
  where c.country='Nigeria'
    and c.is_active=true
    and pg_catalog.lower(pg_catalog.btrim(c.city))=pg_catalog.lower(pg_catalog.btrim(p_city))
    and pg_catalog.lower(pg_catalog.btrim(c.state))=pg_catalog.lower(pg_catalog.btrim(p_state))
  limit 1;

  if v_city_id is null then
    return jsonb_build_object('ready',false,'reason','area_not_enabled','missing_checks','[]'::jsonb);
  end if;

  v_snapshot := private.timovo_service_area_compliance_snapshot(v_city_id,p_service_mode);
  return v_snapshot || pg_catalog.jsonb_build_object(
    'reason',
    case when coalesce((v_snapshot->>'ready')::boolean,false)
      then 'approved' else 'local_approval_required' end
  );
end;
$function$;

revoke all on function public.customer_get_service_area_availability(text,text,text) from public;
grant execute on function public.customer_get_service_area_availability(text,text,text) to anon,authenticated;

create or replace function public.validate_new_booking()
returns trigger
language plpgsql
set search_path = ''
as $function$
declare
  v_service_mode text;
  v_availability jsonb;
begin
  if auth.uid() is null or new.customer_id <> auth.uid() then
    raise exception 'You can only create your own booking';
  end if;

  if nullif(pg_catalog.btrim(coalesce(new.city,'')),'') is null
     or nullif(pg_catalog.btrim(coalesce(new.state,'')),'') is null then
    raise exception 'Choose a valid pickup city and state';
  end if;

  if pg_catalog.lower(pg_catalog.btrim(coalesce(new.service_type,'')))='ride'
     and pg_catalog.lower(pg_catalog.btrim(coalesce(new.vehicle_type,''))) in ('car','economy car','comfort car','executive car') then
    v_service_mode := 'car_ride';
  elsif pg_catalog.lower(pg_catalog.btrim(coalesce(new.service_type,'')))='express'
     and pg_catalog.lower(pg_catalog.btrim(coalesce(new.vehicle_type,'')))='motorcycle' then
    v_service_mode := 'motorcycle_parcel';
  else
    raise exception 'This service and vehicle combination is not currently supported. Choose a car ride or a motorcycle parcel delivery.';
  end if;

  v_availability := public.customer_get_service_area_availability(new.city,new.state,v_service_mode);
  if coalesce((v_availability->>'ready')::boolean,false) is not true then
    raise exception 'TIMOVO has not opened this service in this city yet. Local legal, permit, insurance, vehicle, safety and customer-support checks must be approved before bookings can be accepted.';
  end if;

  if new.customer_offer is not null and new.customer_offer <= 0 then
    raise exception 'Fare offer must be greater than zero';
  end if;

  if new.scheduled_at is not null and (
    new.scheduled_at < pg_catalog.now() + interval '1 hour'
    or new.scheduled_at > pg_catalog.now() + interval '30 days'
  ) then
    raise exception 'Choose a pickup time at least one hour and no more than 30 days ahead';
  end if;

  new.status := 'pending';
  new.driver_id := null;
  return new;
end;
$function$;

-- Attach the validator in the migration itself. The disposable test fixture
-- also installs this trigger explicitly so it can exercise the same boundary.
drop trigger if exists timovo_validate_booking_service_area on public.bookings;
create trigger timovo_validate_booking_service_area
before insert on public.bookings
for each row execute function public.validate_new_booking();
