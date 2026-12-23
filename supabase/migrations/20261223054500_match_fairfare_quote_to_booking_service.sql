create or replace function public.driver_submit_fare_offer_with_quote(
  p_booking_id uuid,
  p_offered_fare numeric,
  p_vehicle_id uuid,
  p_quote_id uuid
) returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_quote private.fairfare_quotes%rowtype;
  v_offer_id uuid;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode = '42501';
  end if;
  if v_driver_id is null or p_booking_id is null or p_vehicle_id is null
     or p_quote_id is null or p_offered_fare is null or p_offered_fare < 100 then
    raise exception 'A valid booking, vehicle, FairFare quote and fare are required';
  end if;
  if exists (select 1 from public.admin_users a where a.user_id = v_driver_id)
     or not exists (select 1 from public.drivers d where d.id = v_driver_id) then
    raise exception 'Only registered driver accounts can submit fare offers' using errcode = '42501';
  end if;
  select * into v_booking from public.bookings where id = p_booking_id for update;
  if not found or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'This booking is no longer accepting offers';
  end if;
  select * into v_quote from private.fairfare_quotes q
  where q.id = p_quote_id and q.booking_id = p_booking_id
    and q.driver_id = v_driver_id and q.vehicle_id = p_vehicle_id for update;
  if not found or v_quote.consumed_at is not null or v_quote.expires_at <= pg_catalog.now() then
    raise exception 'Your FairFare quote has expired or is no longer valid. Refresh the fare estimate.';
  end if;
  if p_offered_fare < v_quote.minimum_passenger_fare then
    raise exception 'This fare is below your FairFare minimum of NGN %', v_quote.minimum_passenger_fare;
  end if;
  if not (
    (v_booking.service_type = 'ride'
      and pg_catalog.lower(pg_catalog.btrim(v_booking.vehicle_type)) in ('car','economy car','comfort car','executive car')
      and v_quote.service_type = 'car_ride')
    or
    (v_booking.service_type = 'express'
      and pg_catalog.lower(pg_catalog.btrim(v_booking.vehicle_type)) = 'motorcycle'
      and v_quote.service_type = 'motorcycle_delivery')
  ) then
    raise exception 'FairFare quote service does not match this booking and vehicle';
  end if;
  if v_booking.scheduled_at is not null
     and (v_booking.scheduled_at < pg_catalog.now()
       or v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes') then
    raise exception 'This booking is outside its active dispatch window';
  end if;
  select * into v_driver from public.drivers d where d.id = v_driver_id for update;
  if not found or v_driver.verification_status <> 'approved'
     or v_driver.is_available is distinct from true
     or not exists (select 1 from public.driver_presence p where p.driver_id = v_driver_id
       and p.updated_at >= pg_catalog.now() - interval '90 seconds'
       and p.latitude between -90 and 90 and p.longitude between -180 and 180)
     or exists (select 1 from public.bookings active_trip where active_trip.driver_id = v_driver_id
       and active_trip.status in ('accepted','arrived','in_progress'))
     or pg_catalog.lower(v_driver.operating_state) is distinct from pg_catalog.lower(v_booking.state)
     or pg_catalog.lower(v_driver.operating_city) is distinct from pg_catalog.lower(v_booking.city)
     or not public.driver_has_current_license(v_driver_id)
     or not exists (select 1 from public.service_cities s
       where pg_catalog.lower(s.state) = pg_catalog.lower(v_booking.state)
         and pg_catalog.lower(s.city) = pg_catalog.lower(v_booking.city)
         and s.country = 'Nigeria' and s.is_active = true) then
    raise exception 'Your driver approval, licence, availability or operating area is not eligible for this booking';
  end if;
  select * into v_vehicle from public.vehicles v
  where v.id = p_vehicle_id and v.driver_id = v_driver_id
    and v.verification_status = 'approved' and public.vehicle_has_current_documents(v.id)
    and v.vehicle_type = case pg_catalog.lower(pg_catalog.btrim(v_booking.vehicle_type))
      when 'motorcycle' then 'motorcycle' when 'van' then 'van' when 'truck' then 'truck'
      when 'car' then 'car' when 'economy car' then 'car'
      when 'comfort car' then 'car' when 'executive car' then 'car' else null end
  for share;
  if not found then
    raise exception 'Select one of your currently approved vehicles that matches this booking';
  end if;
  if exists (select 1 from public.driver_offers o where o.booking_id = p_booking_id
    and o.driver_id = v_driver_id and o.status = 'pending') then
    raise exception 'You already have an active offer for this booking';
  end if;
  insert into public.driver_offers (
    booking_id,driver_id,offered_fare,vehicle_id,negotiation_enabled,negotiation_status
  ) values (p_booking_id,v_driver_id,p_offered_fare,p_vehicle_id,false,'none')
  returning id into v_offer_id;
  update private.fairfare_quotes set consumed_at = pg_catalog.now(), consumed_offer_id = v_offer_id
  where id = p_quote_id and consumed_at is null;
  if not found then
    raise exception 'FairFare quote was already used. Refresh the fare estimate.';
  end if;
  return v_offer_id;
end;
$function$;
revoke all on function public.driver_submit_fare_offer_with_quote(uuid,numeric,uuid,uuid) from public, anon;
grant execute on function public.driver_submit_fare_offer_with_quote(uuid,numeric,uuid,uuid) to authenticated;
