CREATE OR REPLACE FUNCTION public.driver_counter_customer_offer(p_offer_id uuid, p_counter_fare numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_driver_id uuid := auth.uid();
  v_booking_id uuid;
  v_booking public.bookings%rowtype;
  v_offer public.driver_offers%rowtype;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_minimum numeric;
BEGIN
  IF v_driver_id IS NULL OR p_counter_fare IS NULL OR p_counter_fare < 100 THEN
    RAISE EXCEPTION 'Enter a valid counteroffer of at least ₦100';
  END IF;

  SELECT o.booking_id INTO v_booking_id
  FROM public.driver_offers o
  WHERE o.id=p_offer_id AND o.driver_id=v_driver_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'This driver offer is no longer available'; END IF;

  SELECT * INTO v_booking
  FROM public.bookings
  WHERE id=v_booking_id
  FOR UPDATE;
  IF NOT FOUND OR v_booking.status <> 'pending' OR v_booking.driver_id IS NOT NULL THEN
    RAISE EXCEPTION 'This booking is no longer available';
  END IF;

  IF v_booking.scheduled_at IS NOT NULL AND v_booking.scheduled_at < pg_catalog.now() THEN
    RAISE EXCEPTION 'The scheduled pickup time has passed';
  END IF;
  IF v_booking.scheduled_at IS NOT NULL AND v_booking.scheduled_at > pg_catalog.now()+interval '30 minutes' THEN
    RAISE EXCEPTION 'This scheduled booking is not yet in its driver dispatch window';
  END IF;

  SELECT * INTO v_driver
  FROM public.drivers d
  WHERE d.id=v_driver_id
  FOR UPDATE;

  IF NOT FOUND
    OR v_driver.verification_status <> 'approved'
    OR v_driver.is_available IS DISTINCT FROM true
    OR NOT public.driver_has_current_license(v_driver_id)
    OR pg_catalog.lower(v_driver.operating_state) IS DISTINCT FROM pg_catalog.lower(v_booking.state)
    OR pg_catalog.lower(v_driver.operating_city) IS DISTINCT FROM pg_catalog.lower(v_booking.city)
    OR EXISTS (
      SELECT 1 FROM public.bookings active_trip
      WHERE active_trip.driver_id=v_driver_id
        AND active_trip.status IN ('accepted','arrived','in_progress')
    )
    OR NOT EXISTS (
      SELECT 1 FROM public.driver_presence p
      WHERE p.driver_id=v_driver_id
        AND p.updated_at >= pg_catalog.now()-interval '90 seconds'
        AND p.latitude BETWEEN -90 AND 90
        AND p.longitude BETWEEN -180 AND 180
    )
    OR NOT EXISTS (
      SELECT 1 FROM public.service_cities s
      WHERE pg_catalog.lower(s.state)=pg_catalog.lower(v_booking.state)
        AND pg_catalog.lower(s.city)=pg_catalog.lower(v_booking.city)
        AND s.country='Nigeria'
        AND s.is_active=true
    ) THEN
    RAISE EXCEPTION 'You are no longer eligible to negotiate this booking';
  END IF;

  SELECT * INTO v_offer
  FROM public.driver_offers
  WHERE id=p_offer_id AND booking_id=v_booking_id AND driver_id=v_driver_id
  FOR UPDATE;

  IF NOT FOUND OR v_offer.status <> 'pending'
    OR v_offer.negotiation_status <> 'countered'
    OR v_offer.passenger_counter_fare IS NULL THEN
    RAISE EXCEPTION 'There is no active passenger counteroffer to revise';
  END IF;

  SELECT t.minimum_fare INTO v_minimum
  FROM public.driver_offer_private_terms t
  WHERE t.offer_id=p_offer_id AND t.driver_id=v_driver_id;

  IF v_minimum IS NULL OR p_counter_fare < v_minimum THEN
    RAISE EXCEPTION 'Your counteroffer must meet your private minimum fare';
  END IF;
  IF p_counter_fare <= v_offer.passenger_counter_fare OR p_counter_fare >= v_offer.offered_fare THEN
    RAISE EXCEPTION 'Your counteroffer must be higher than the passenger offer and lower than your original fare';
  END IF;

  SELECT * INTO v_vehicle
  FROM public.vehicles v
  WHERE v.id=v_offer.vehicle_id
    AND v.driver_id=v_driver_id
    AND v.verification_status='approved'
    AND public.vehicle_has_current_documents(v.id)
    AND public.driver_has_current_license(v_driver_id)
    AND v.vehicle_type=CASE pg_catalog.lower(pg_catalog.btrim(v_booking.vehicle_type))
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
    RAISE EXCEPTION 'Your selected vehicle is no longer eligible for this booking';
  END IF;

  UPDATE public.driver_offers
  SET driver_counter_fare=p_counter_fare,
      negotiation_status='driver_countered',
      counter_response_at=pg_catalog.now()
  WHERE id=p_offer_id;

  RETURN pg_catalog.jsonb_build_object('offer_id',p_offer_id,'negotiation_status','driver_countered');
END;
$function$;

REVOKE ALL ON FUNCTION public.driver_counter_customer_offer(uuid,numeric) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_counter_customer_offer(uuid,numeric) TO authenticated;