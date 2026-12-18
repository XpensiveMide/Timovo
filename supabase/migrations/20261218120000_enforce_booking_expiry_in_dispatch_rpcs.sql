-- Enforce expiry in both dispatch write RPCs, independent of the cleanup cron.
-- Replace the full definitions rather than text-patching pg_get_functiondef:
-- PostgreSQL normalizes function source formatting/case, so exact text anchors
-- are brittle and can fail even when the expected logic is present.

CREATE OR REPLACE FUNCTION public.driver_submit_fare_offer(
  p_booking_id uuid,
  p_offered_fare numeric,
  p_minimum_fare numeric,
  p_vehicle_id uuid
)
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
     OR p_offered_fare < 100 OR p_minimum_fare <> p_offered_fare THEN
    RAISE EXCEPTION 'Enter one valid driver fare of at least 100';
  END IF;

  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_driver_id)
     OR NOT EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = v_driver_id) THEN
    RAISE EXCEPTION 'Only registered driver accounts can submit fare offers' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_booking
  FROM public.bookings
  WHERE id = p_booking_id
  FOR UPDATE;

  IF NOT FOUND OR v_booking.status <> 'pending' OR v_booking.driver_id IS NOT NULL THEN
    RAISE EXCEPTION 'This booking is no longer accepting offers';
  END IF;

  IF v_booking.scheduled_at IS NULL
     AND v_booking.created_at <= pg_catalog.now() - interval '30 minutes' THEN
    RAISE EXCEPTION 'This immediate booking has expired';
  END IF;

  IF v_booking.scheduled_at IS NOT NULL
     AND (v_booking.scheduled_at <= pg_catalog.now()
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
    WHERE o.booking_id = p_booking_id
      AND o.driver_id = v_driver_id
      AND o.status = 'pending'
  ) THEN
    RAISE EXCEPTION 'You already have an active offer for this booking';
  END IF;

  INSERT INTO public.driver_offers (
    booking_id, driver_id, offered_fare, vehicle_id,
    negotiation_enabled, negotiation_status
  )
  VALUES (
    p_booking_id, v_driver_id, p_offered_fare, p_vehicle_id,
    false, 'none'
  )
  RETURNING id INTO v_offer_id;

  RETURN v_offer_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.customer_accept_driver_offer(p_offer_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  v_customer_id uuid := auth.uid();
  v_booking_id uuid;
  v_driver_id uuid;
  v_vehicle_id uuid;
  v_offer public.driver_offers%rowtype;
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_fare numeric;
BEGIN
  -- A driver account needs an explicitly approved passenger-workspace grant.
  -- SECURITY DEFINER bypasses row policies, so enforce the capability here.
  IF NOT public.timovo_has_passenger_workspace() THEN
    RAISE EXCEPTION 'An approved passenger workspace is required.' USING ERRCODE = '42501';
  END IF;

  -- Administrators are never passenger accounts.
  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid())) THEN
    RAISE EXCEPTION 'Only passenger accounts can use this action' USING ERRCODE = '42501';
  END IF;

  IF v_customer_id IS NULL THEN
    RAISE EXCEPTION 'You must be signed in to accept a driver offer';
  END IF;

  SELECT o.booking_id, o.driver_id INTO v_booking_id, v_driver_id
  FROM public.driver_offers o
  WHERE o.id = p_offer_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'This driver offer no longer exists';
  END IF;

  SELECT * INTO v_booking
  FROM public.bookings
  WHERE id = v_booking_id
  FOR UPDATE;

  IF NOT FOUND OR v_booking.customer_id IS DISTINCT FROM v_customer_id
     OR v_booking.status <> 'pending' OR v_booking.driver_id IS NOT NULL THEN
    RAISE EXCEPTION 'You cannot accept an offer for this booking, or the booking is no longer available';
  END IF;

  IF v_booking.scheduled_at IS NULL
     AND v_booking.created_at <= pg_catalog.now() - interval '30 minutes' THEN
    RAISE EXCEPTION 'This immediate booking has expired';
  END IF;

  IF v_booking.scheduled_at IS NOT NULL
     AND v_booking.scheduled_at <= pg_catalog.now() THEN
    RAISE EXCEPTION 'The scheduled pickup time has passed';
  END IF;

  IF v_booking.scheduled_at IS NOT NULL
     AND v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes' THEN
    RAISE EXCEPTION 'This scheduled booking is not yet in its driver dispatch window';
  END IF;

  SELECT * INTO v_driver
  FROM public.drivers
  WHERE id = v_driver_id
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
     OR NOT EXISTS (
       SELECT 1 FROM public.service_cities s
       WHERE pg_catalog.lower(s.state) = pg_catalog.lower(v_booking.state)
         AND pg_catalog.lower(s.city) = pg_catalog.lower(v_booking.city)
         AND s.country = 'Nigeria' AND s.is_active = true
     ) THEN
    RAISE EXCEPTION 'This driver is no longer approved, available, or serving this location';
  END IF;

  SELECT * INTO v_offer
  FROM public.driver_offers
  WHERE id = p_offer_id
    AND booking_id = v_booking_id
    AND driver_id = v_driver_id
  FOR UPDATE;

  IF NOT FOUND OR v_offer.status <> 'pending' THEN
    RAISE EXCEPTION 'This driver offer is no longer available';
  END IF;

  IF v_offer.negotiation_status IS DISTINCT FROM 'none'
     OR v_offer.negotiation_enabled IS DISTINCT FROM false THEN
    RAISE EXCEPTION 'This offer is not a valid final driver-set fare';
  END IF;
  v_fare := v_offer.offered_fare;

  v_vehicle_id := v_offer.vehicle_id;
  IF v_vehicle_id IS NULL THEN
    RAISE EXCEPTION 'The offer has no assigned vehicle';
  END IF;

  SELECT * INTO v_vehicle
  FROM public.vehicles v
  WHERE v.id = v_vehicle_id
    AND v.driver_id = v_driver_id
    AND v.verification_status = 'approved'
    AND public.vehicle_has_current_documents(v.id)
    AND public.driver_has_current_license(v_driver_id)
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
    RAISE EXCEPTION 'The vehicle selected for this offer is no longer approved or does not match the booking';
  END IF;

  PERFORM pg_catalog.set_config('timovo.accept_offer','on',true);
  PERFORM pg_catalog.set_config('timovo.driver_availability','on',true);

  UPDATE public.bookings
  SET driver_id = v_driver_id,
      vehicle_id = v_vehicle_id,
      status = 'accepted',
      agreed_fare = v_fare
  WHERE id = v_booking_id;

  UPDATE public.driver_offers
  SET status = CASE WHEN id = p_offer_id THEN 'accepted' ELSE 'rejected' END
  WHERE booking_id = v_booking_id AND status = 'pending';

  UPDATE public.driver_offers
  SET status = 'rejected'
  WHERE driver_id = v_driver_id AND id <> p_offer_id AND status = 'pending';

  UPDATE public.drivers SET is_available = false WHERE id = v_driver_id;

  RETURN jsonb_build_object(
    'booking_id',v_booking_id,'customer_id',v_customer_id,
    'driver_id',v_driver_id,'vehicle_id',v_vehicle_id,
    'status','accepted','offer_id',p_offer_id,
    'agreed_fare',v_fare,'currency','NGN'
  );
END;
$function$;

COMMENT ON FUNCTION public.driver_submit_fare_offer(uuid,numeric,numeric,uuid) IS
  'Submits one final driver-set fare quote. The legacy minimum-fare argument must equal the quote; expired bookings are rejected.';
COMMENT ON FUNCTION public.customer_accept_driver_offer(uuid) IS
  'Passenger-only acceptance of the original driver-set fare; expired bookings cannot be accepted.';
