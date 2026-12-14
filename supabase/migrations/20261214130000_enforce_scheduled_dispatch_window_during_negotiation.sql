-- Prevent stale scheduled reservations from continuing fare negotiation
-- after their 30-minute dispatch window has closed.
CREATE OR REPLACE FUNCTION public.customer_counter_driver_offer(p_offer_id uuid, p_counter_fare numeric)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_customer_id uuid := auth.uid();
  v_offer public.driver_offers%rowtype;
  v_booking public.bookings%rowtype;
  v_booking_id uuid;
BEGIN
  IF v_customer_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.profiles p WHERE p.id = v_customer_id AND p.role = 'customer'
  ) THEN
    RAISE EXCEPTION 'Sign in as a passenger to make a counteroffer';
  END IF;
  IF p_counter_fare IS NULL OR p_counter_fare < 100 THEN
    RAISE EXCEPTION 'Enter a valid counteroffer of at least ₦100';
  END IF;

  SELECT o.booking_id INTO v_booking_id FROM public.driver_offers o WHERE o.id = p_offer_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'This driver offer is no longer available'; END IF;

  SELECT * INTO v_booking FROM public.bookings WHERE id = v_booking_id FOR UPDATE;
  IF NOT FOUND OR v_booking.customer_id IS DISTINCT FROM v_customer_id THEN
    RAISE EXCEPTION 'This booking or driver offer is no longer available';
  END IF;
  IF v_booking.status <> 'pending' OR v_booking.driver_id IS NOT NULL THEN
    RAISE EXCEPTION 'This booking or driver offer is no longer available';
  END IF;
  IF v_booking.scheduled_at IS NOT NULL AND v_booking.scheduled_at < pg_catalog.now() THEN
    RAISE EXCEPTION 'The scheduled pickup time has passed';
  END IF;
  IF v_booking.scheduled_at IS NOT NULL
     AND v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes' THEN
    RAISE EXCEPTION 'This scheduled booking is not yet in its driver dispatch window';
  END IF;

  SELECT * INTO v_offer FROM public.driver_offers
  WHERE id = p_offer_id AND booking_id = v_booking_id FOR UPDATE;
  IF NOT FOUND OR v_booking.status <> 'pending' OR v_booking.driver_id IS NOT NULL
     OR v_offer.status <> 'pending' OR v_offer.negotiation_status <> 'none' THEN
    RAISE EXCEPTION 'This booking or driver offer is no longer available';
  END IF;

  IF p_counter_fare >= v_offer.offered_fare THEN
    RAISE EXCEPTION 'Accept the driver offer instead of sending a higher counteroffer';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.driver_offer_private_terms t
    WHERE t.offer_id = p_offer_id AND t.driver_id = v_offer.driver_id
  ) THEN
    RAISE EXCEPTION 'This driver offer does not support counteroffers';
  END IF;

  UPDATE public.driver_offers
  SET passenger_counter_fare = p_counter_fare,
      negotiation_status = 'countered',
      countered_at = pg_catalog.now(),
      counter_response_at = NULL
  WHERE id = p_offer_id;

  RETURN pg_catalog.jsonb_build_object('offer_id',p_offer_id,'negotiation_status','countered');
END;
$function$;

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
  v_minimum numeric;
BEGIN
  IF v_driver_id IS NULL OR p_counter_fare IS NULL OR p_counter_fare < 100 THEN
    RAISE EXCEPTION 'Enter a valid counteroffer of at least ₦100';
  END IF;

  SELECT o.booking_id INTO v_booking_id
  FROM public.driver_offers o
  WHERE o.id = p_offer_id AND o.driver_id = v_driver_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'This driver offer is no longer available'; END IF;

  SELECT * INTO v_booking FROM public.bookings
  WHERE id = v_booking_id FOR UPDATE;
  IF NOT FOUND OR v_booking.status <> 'pending' OR v_booking.driver_id IS NOT NULL THEN
    RAISE EXCEPTION 'This booking is no longer available';
  END IF;
  IF v_booking.scheduled_at IS NOT NULL AND v_booking.scheduled_at < pg_catalog.now() THEN
    RAISE EXCEPTION 'The scheduled pickup time has passed';
  END IF;
  IF v_booking.scheduled_at IS NOT NULL
     AND v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes' THEN
    RAISE EXCEPTION 'This scheduled booking is not yet in its driver dispatch window';
  END IF;

  SELECT * INTO v_offer FROM public.driver_offers
  WHERE id = p_offer_id AND booking_id = v_booking_id AND driver_id = v_driver_id
  FOR UPDATE;
  IF NOT FOUND OR v_offer.status <> 'pending'
     OR v_offer.negotiation_status <> 'countered'
     OR v_offer.passenger_counter_fare IS NULL THEN
    RAISE EXCEPTION 'There is no active passenger counteroffer to revise';
  END IF;

  SELECT t.minimum_fare INTO v_minimum
  FROM public.driver_offer_private_terms t
  WHERE t.offer_id = p_offer_id AND t.driver_id = v_driver_id;
  IF v_minimum IS NULL OR p_counter_fare < v_minimum THEN
    RAISE EXCEPTION 'Your counteroffer must meet your private minimum fare';
  END IF;
  IF p_counter_fare <= v_offer.passenger_counter_fare
     OR p_counter_fare >= v_offer.offered_fare THEN
    RAISE EXCEPTION 'Your counteroffer must be higher than the passenger offer and lower than your original fare';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.drivers d
    WHERE d.id = v_driver_id AND d.verification_status = 'approved'
      AND d.is_available IS TRUE
      AND lower(d.operating_state) = lower(v_booking.state)
      AND lower(d.operating_city) = lower(v_booking.city)
      AND public.driver_has_current_license(v_driver_id)
  ) THEN
    RAISE EXCEPTION 'You are no longer eligible to negotiate this booking';
  END IF;

  UPDATE public.driver_offers
  SET driver_counter_fare = p_counter_fare,
      negotiation_status = 'driver_countered',
      counter_response_at = pg_catalog.now()
  WHERE id = p_offer_id;

  RETURN pg_catalog.jsonb_build_object('offer_id',p_offer_id,'negotiation_status','driver_countered');
END;
$function$;
