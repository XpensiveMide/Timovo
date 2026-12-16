create or replace function public.driver_submit_fare_offer(
  p_booking_id uuid,
  p_offered_fare numeric,
  p_minimum_fare numeric,
  p_vehicle_id uuid
)
returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_offer_id uuid;
begin
  if v_driver_id is null or p_booking_id is null or p_vehicle_id is null
     or p_offered_fare is null or p_minimum_fare is null
     or p_offered_fare < 100 or p_minimum_fare <> p_offered_fare then
    raise exception 'Enter one valid driver fare of at least 100';
  end if;

  if exists (select 1 from public.admin_users a where a.user_id = v_driver_id)
     or not exists (select 1 from public.drivers d where d.id = v_driver_id) then
    raise exception 'Only registered driver accounts can submit fare offers' using errcode = '42501';
  end if;

  select * into v_booking from public.bookings where id = p_booking_id for update;
  if not found or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'This booking is no longer accepting offers';
  end if;

  if v_booking.scheduled_at is not null
     and (v_booking.scheduled_at < pg_catalog.now()
       or v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes') then
    raise exception 'This booking is outside its active dispatch window';
  end if;

  select * into v_driver from public.drivers d where d.id = v_driver_id for update;
  if not found or v_driver.verification_status <> 'approved'
     or v_driver.is_available is distinct from true
     or not exists (
       select 1 from public.driver_presence p
       where p.driver_id = v_driver_id
         and p.updated_at >= pg_catalog.now() - interval '90 seconds'
         and p.latitude between -90 and 90 and p.longitude between -180 and 180
     )
     or exists (
       select 1 from public.bookings active_trip
       where active_trip.driver_id = v_driver_id
         and active_trip.status in ('accepted','arrived','in_progress')
     )
     or pg_catalog.lower(v_driver.operating_state) is distinct from pg_catalog.lower(v_booking.state)
     or pg_catalog.lower(v_driver.operating_city) is distinct from pg_catalog.lower(v_booking.city)
     or not public.driver_has_current_license(v_driver_id)
     or not exists (
       select 1 from public.service_cities s
       where pg_catalog.lower(s.state) = pg_catalog.lower(v_booking.state)
         and pg_catalog.lower(s.city) = pg_catalog.lower(v_booking.city)
         and s.country = 'Nigeria' and s.is_active = true
     ) then
    raise exception 'Your driver approval, licence, availability or operating area is not eligible for this booking';
  end if;

  select * into v_vehicle
  from public.vehicles v
  where v.id = p_vehicle_id and v.driver_id = v_driver_id
    and v.verification_status = 'approved'
    and public.vehicle_has_current_documents(v.id)
    and v.vehicle_type = case pg_catalog.lower(pg_catalog.btrim(v_booking.vehicle_type))
      when 'motorcycle' then 'motorcycle'
      when 'van' then 'van'
      when 'truck' then 'truck'
      when 'car' then 'car'
      when 'economy car' then 'car'
      when 'comfort car' then 'car'
      when 'executive car' then 'car'
      else null
    end
  for share;
  if not found then
    raise exception 'Select one of your currently approved vehicles that matches this booking';
  end if;

  if exists (
    select 1 from public.driver_offers o
    where o.booking_id = p_booking_id and o.driver_id = v_driver_id and o.status = 'pending'
  ) then
    raise exception 'You already have an active offer for this booking';
  end if;

  insert into public.driver_offers (
    booking_id,driver_id,offered_fare,vehicle_id,negotiation_enabled,negotiation_status
  )
  values (p_booking_id,v_driver_id,p_offered_fare,p_vehicle_id,false,'none')
  returning id into v_offer_id;

  return v_offer_id;
end;
$function$;

comment on function public.driver_submit_fare_offer(uuid,numeric,numeric,uuid) is
  'Submits one final driver-set fare quote. The legacy minimum-fare argument must equal the quote and no private negotiation terms are stored.';