-- Re-apply strict driver-set fares after the dual-workspace migration.
-- The earlier dual-workspace migration redefined this RPC with the retired
-- private-minimum/counteroffer implementation. This later migration is the
-- authoritative final pricing policy: one final driver quote, passenger
-- accept/decline only. The legacy argument remains for RPC compatibility and
-- must exactly equal the offered fare; no private terms are written.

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

REVOKE ALL ON FUNCTION public.driver_submit_fare_offer(uuid,numeric,numeric,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_submit_fare_offer(uuid,numeric,numeric,uuid) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.customer_counter_driver_offer(uuid,numeric) FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.driver_respond_to_counteroffer(uuid,boolean) FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.driver_counter_customer_offer(uuid,numeric) FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.customer_decline_driver_counteroffer(uuid) FROM PUBLIC, anon, authenticated, service_role;

COMMENT ON FUNCTION public.driver_submit_fare_offer(uuid,numeric,numeric,uuid) IS
  'Submits one final driver-set fare quote. The legacy minimum-fare argument must equal the quote; no private negotiation terms are stored.';
