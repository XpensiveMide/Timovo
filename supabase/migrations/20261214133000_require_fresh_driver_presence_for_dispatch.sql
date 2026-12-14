CREATE OR REPLACE FUNCTION public.customer_accept_driver_offer(p_offer_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare
  v_customer_id uuid := auth.uid();
  v_booking_id uuid;
  v_driver_id uuid;
  v_vehicle_id uuid;
  v_offer public.driver_offers%rowtype;
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_fare numeric;
begin
  if exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
     or exists (select 1 from public.drivers d where d.id = (select auth.uid())) then
    raise exception 'Only passenger accounts can use this action' using errcode = '42501';
  end if;

  if v_customer_id is null then
    raise exception 'You must be signed in to accept a driver offer';
  end if;

  select o.booking_id,o.driver_id into v_booking_id,v_driver_id
  from public.driver_offers o where o.id = p_offer_id;
  if not found then raise exception 'This driver offer no longer exists'; end if;

  select * into v_booking from public.bookings
  where id = v_booking_id for update;
  if not found or v_booking.customer_id is distinct from v_customer_id
    or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'You cannot accept an offer for this booking, or the booking is no longer available';
  end if;

  if v_booking.scheduled_at is not null and v_booking.scheduled_at < now() then
    raise exception 'The scheduled pickup time has passed';
  end if;
  if v_booking.scheduled_at is not null
    and v_booking.scheduled_at > now() + interval '30 minutes' then
    raise exception 'This scheduled booking is not yet in its driver dispatch window';
  end if;

  select * into v_driver from public.drivers where id = v_driver_id for update;
  if not found or v_driver.verification_status <> 'approved'
    or v_driver.is_available is distinct from true
    or NOT EXISTS (
       SELECT 1 FROM public.driver_presence p
       WHERE p.driver_id = v_driver_id
         AND p.updated_at >= pg_catalog.now() - interval '90 seconds'
         AND p.latitude BETWEEN -90 AND 90
         AND p.longitude BETWEEN -180 AND 180
     )
    or exists (
      select 1 from public.bookings active_trip
      where active_trip.driver_id = v_driver_id
        and active_trip.status in ('accepted','arrived','in_progress')
    )
    or lower(v_driver.operating_state) is distinct from lower(v_booking.state)
    or lower(v_driver.operating_city) is distinct from lower(v_booking.city)
    or not exists (
      select 1 from public.service_cities s
      where lower(s.state) = lower(v_booking.state)
        and lower(s.city) = lower(v_booking.city)
        and s.country = 'Nigeria' and s.is_active = true
    ) then
    raise exception 'This driver is no longer approved, available, or serving this location';
  end if;

  select * into v_offer from public.driver_offers
  where id = p_offer_id and booking_id = v_booking_id and driver_id = v_driver_id
  for update;
  if not found or v_offer.status <> 'pending' then
    raise exception 'This driver offer is no longer available';
  end if;

  if v_offer.negotiation_status = 'driver_countered' then
    if v_offer.driver_counter_fare is null then
      raise exception 'The revised driver fare is no longer available';
    end if;
    v_fare := v_offer.driver_counter_fare;
  elsif v_offer.negotiation_status in ('none','countered','rejected','driver_counter_declined') then
    v_fare := v_offer.offered_fare;
  else
    raise exception 'Respond to the active counteroffer before accepting this fare';
  end if;

  v_vehicle_id := v_offer.vehicle_id;
  if v_vehicle_id is null then
    raise exception 'The offer has no assigned vehicle';
  end if;

  select * into v_vehicle
  from public.vehicles v
  where v.id = v_vehicle_id
    and v.driver_id = v_driver_id
    and v.verification_status = 'approved'
    and public.vehicle_has_current_documents(v.id)
    and public.driver_has_current_license(v_driver_id)
    and v.vehicle_type = case lower(btrim(v_booking.vehicle_type))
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
    raise exception 'The vehicle selected for this offer is no longer approved or does not match the booking';
  end if;

  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  perform pg_catalog.set_config('timovo.driver_availability','on',true);

  update public.bookings
  set driver_id = v_driver_id,
      vehicle_id = v_vehicle_id,
      status = 'accepted',
      agreed_fare = v_fare
  where id = v_booking_id;

  update public.driver_offers
  set status = case when id = p_offer_id then 'accepted' else 'rejected' end,
      negotiation_status = case when id = p_offer_id then 'accepted' else negotiation_status end,
      counter_response_at = case when id = p_offer_id then now() else counter_response_at end,
      passenger_counter_fare = case when id = p_offer_id and v_offer.negotiation_status = 'countered' then null else passenger_counter_fare end
  where booking_id = v_booking_id and status = 'pending';

  update public.driver_offers set status = 'rejected'
  where driver_id = v_driver_id and id <> p_offer_id and status = 'pending';

  update public.drivers set is_available = false where id = v_driver_id;

  return jsonb_build_object(
    'booking_id',v_booking_id,'customer_id',v_customer_id,
    'driver_id',v_driver_id,'vehicle_id',v_vehicle_id,
    'status','accepted','offer_id',p_offer_id,
    'agreed_fare',v_fare,'currency','NGN'
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.driver_respond_to_counteroffer(p_offer_id uuid, p_accept boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_driver_id uuid := auth.uid();
  v_offer public.driver_offers%rowtype;
  v_booking public.bookings%rowtype;
  v_booking_id uuid;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_minimum numeric;
  v_fare numeric;
begin
  if v_driver_id is null then raise exception 'Sign in as a driver'; end if;
  if p_accept is null then raise exception 'Choose whether to accept or decline the counteroffer'; end if;

  select o.booking_id into v_booking_id from public.driver_offers o
  where o.id = p_offer_id and o.driver_id = v_driver_id;
  if not found then raise exception 'There is no active passenger counteroffer for this driver offer'; end if;

  select * into v_booking from public.bookings where id = v_booking_id for update;
  if not found or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'This booking is no longer available';
  end if;

  select * into v_offer from public.driver_offers
  where id = p_offer_id and booking_id = v_booking_id and driver_id = v_driver_id for update;
  if not found or v_offer.status <> 'pending' or v_offer.negotiation_status <> 'countered'
     or v_offer.passenger_counter_fare is null then
    raise exception 'This booking is no longer available';
  end if;

  -- A driver must always be able to decline, even when the passenger's
  -- proposed fare is below the driver's private minimum.
  if not p_accept then
    update public.driver_offers
    set negotiation_status = 'rejected',
        counter_response_at = pg_catalog.now()
    where id = p_offer_id;
    return jsonb_build_object('offer_id',p_offer_id,'negotiation_status','rejected');
  end if;

  -- The private minimum is relevant only when the driver chooses to accept.
  select t.minimum_fare into v_minimum
  from public.driver_offer_private_terms t
  where t.offer_id = p_offer_id and t.driver_id = v_driver_id;
  if v_minimum is null or v_offer.passenger_counter_fare < v_minimum then
    raise exception 'This counteroffer cannot be accepted';
  end if;

  select * into v_driver from public.drivers
  where id = v_driver_id for update;
  if not found or v_driver.verification_status <> 'approved'
     or v_driver.is_available is distinct from true
     or NOT EXISTS (
       SELECT 1 FROM public.driver_presence p
       WHERE p.driver_id = v_driver_id
         AND p.updated_at >= pg_catalog.now() - interval '90 seconds'
         AND p.latitude BETWEEN -90 AND 90
         AND p.longitude BETWEEN -180 AND 180
     )
     or exists (
       select 1 from public.bookings active_trip
       where active_trip.driver_id = v_driver_id
         and active_trip.status in ('accepted','arrived','in_progress')
     )
     or lower(v_driver.operating_state) is distinct from lower(v_booking.state)
     or lower(v_driver.operating_city) is distinct from lower(v_booking.city)
     or not public.driver_has_current_license(v_driver_id)
     or (v_booking.scheduled_at is not null and v_booking.scheduled_at < pg_catalog.now())
     or (v_booking.scheduled_at is not null and v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes')
     or not exists (select 1 from public.service_cities s where lower(s.state)=lower(v_booking.state) and lower(s.city)=lower(v_booking.city) and s.country='Nigeria' and s.is_active=true) then
    raise exception 'You are no longer eligible to accept this booking';
  end if;

  select * into v_vehicle from public.vehicles v
  where v.id = v_offer.vehicle_id and v.driver_id = v_driver_id
    and v.verification_status = 'approved'
    and public.vehicle_has_current_documents(v.id)
    and v.vehicle_type = case lower(btrim(v_booking.vehicle_type))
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
  if not found then raise exception 'Your selected vehicle is no longer eligible'; end if;

  v_fare := v_offer.passenger_counter_fare;
  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  perform pg_catalog.set_config('timovo.driver_availability','on',true);

  update public.bookings
  set driver_id = v_driver_id,
      vehicle_id = v_offer.vehicle_id,
      status = 'accepted',
      agreed_fare = v_fare
  where id = v_booking.id;

  update public.driver_offers
  set status = case when id = p_offer_id then 'accepted' else 'rejected' end,
      negotiation_status = case when id = p_offer_id then 'accepted' else negotiation_status end,
      counter_response_at = case when id = p_offer_id then pg_catalog.now() else counter_response_at end
  where booking_id = v_booking.id and status = 'pending';

  -- Match the established acceptance path: once a driver is assigned, close
  -- that driver's other pending offers so they cannot accept multiple trips.
  update public.driver_offers
  set status = 'rejected'
  where driver_id = v_driver_id and id <> p_offer_id and status = 'pending';

  update public.drivers set is_available = false where id = v_driver_id;

  return jsonb_build_object(
    'booking_id',v_booking.id,'driver_id',v_driver_id,'vehicle_id',v_offer.vehicle_id,
    'offer_id',p_offer_id,'status','accepted','agreed_fare',v_fare,'currency','NGN'
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.driver_submit_fare_offer(p_booking_id uuid, p_offered_fare numeric, p_minimum_fare numeric, p_vehicle_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_driver_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_offer_id uuid;
BEGIN
  IF v_driver_id IS NULL OR p_booking_id IS NULL OR p_vehicle_id IS NULL
     OR p_offered_fare IS NULL OR p_minimum_fare IS NULL
     OR p_minimum_fare < 100 OR p_offered_fare < p_minimum_fare THEN
    RAISE EXCEPTION 'Enter a valid booking, vehicle and driver fare';
  END IF;

  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_driver_id)
     OR NOT EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = v_driver_id) THEN
    RAISE EXCEPTION 'Only registered driver accounts can submit fare offers' USING ERRCODE = '42501';
  END IF;

  -- Lock the booking first, matching the lock order used by acceptance and counteroffer RPCs.
  SELECT * INTO v_booking
  FROM public.bookings
  WHERE id = p_booking_id
  FOR UPDATE;

  IF NOT FOUND OR v_booking.status <> 'pending' OR v_booking.driver_id IS NOT NULL THEN
    RAISE EXCEPTION 'This booking is no longer accepting offers';
  END IF;

  IF v_booking.scheduled_at IS NOT NULL
     AND (v_booking.scheduled_at < pg_catalog.now()
       OR v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes') THEN
    RAISE EXCEPTION 'This booking is outside its active dispatch window';
  END IF;

  SELECT * INTO v_driver
  FROM public.drivers d
  WHERE d.id = v_driver_id
  FOR UPDATE;

  IF NOT FOUND OR v_driver.verification_status <> 'approved'
     OR v_driver.is_available IS DISTINCT FROM true
     OR NOT EXISTS (
       SELECT 1 FROM public.driver_presence p
       WHERE p.driver_id = v_driver_id
         AND p.updated_at >= pg_catalog.now() - interval '90 seconds'
         AND p.latitude BETWEEN -90 AND 90
         AND p.longitude BETWEEN -180 AND 180
     )
     OR EXISTS (
       SELECT 1 FROM public.bookings active_trip
       WHERE active_trip.driver_id = v_driver_id
         AND active_trip.status IN ('accepted','arrived','in_progress')
     )

     OR pg_catalog.lower(v_driver.operating_state) IS DISTINCT FROM pg_catalog.lower(v_booking.state)
     OR pg_catalog.lower(v_driver.operating_city) IS DISTINCT FROM pg_catalog.lower(v_booking.city)
     OR NOT public.driver_has_current_license(v_driver_id)
     OR NOT EXISTS (
       SELECT 1 FROM public.service_cities s
       WHERE pg_catalog.lower(s.state) = pg_catalog.lower(v_booking.state)
         AND pg_catalog.lower(s.city) = pg_catalog.lower(v_booking.city)
         AND s.country = 'Nigeria' AND s.is_active = true
     ) THEN
    RAISE EXCEPTION 'Your driver approval, licence, availability or operating area is not eligible for this booking';
  END IF;

  SELECT * INTO v_vehicle
  FROM public.vehicles v
  WHERE v.id = p_vehicle_id
    AND v.driver_id = v_driver_id
    AND v.verification_status = 'approved'
    AND public.vehicle_has_current_documents(v.id)
    AND v.vehicle_type = CASE pg_catalog.lower(pg_catalog.btrim(v_booking.vehicle_type))
      WHEN 'motorcycle' THEN 'motorcycle'
      WHEN 'van' THEN 'van'
      WHEN 'truck' THEN 'truck'
      WHEN 'car' THEN 'car'
      WHEN 'economy car' THEN 'car'
      WHEN 'comfort car' THEN 'car'
      WHEN 'executive car' THEN 'car'
      ELSE NULL
    END
  FOR SHARE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Select one of your currently approved vehicles that matches this booking';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.driver_offers o
    WHERE o.booking_id = p_booking_id AND o.driver_id = v_driver_id AND o.status = 'pending'
  ) THEN
    RAISE EXCEPTION 'You already have an active offer for this booking';
  END IF;

  INSERT INTO public.driver_offers (booking_id, driver_id, offered_fare, vehicle_id)
  VALUES (p_booking_id, v_driver_id, p_offered_fare, p_vehicle_id)
  RETURNING id INTO v_offer_id;

  INSERT INTO public.driver_offer_private_terms (offer_id, driver_id, minimum_fare)
  VALUES (v_offer_id, v_driver_id, p_minimum_fare);

  UPDATE public.driver_offers
  SET negotiation_enabled = true
  WHERE id = v_offer_id;

  RETURN v_offer_id;
END;
$function$
