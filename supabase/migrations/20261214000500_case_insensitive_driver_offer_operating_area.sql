CREATE OR REPLACE FUNCTION public.validate_driver_offer()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
BEGIN
  IF v_user IS NULL OR new.driver_id IS DISTINCT FROM v_user THEN
    RAISE EXCEPTION 'You can only submit offers as yourself';
  END IF;
  IF new.offered_fare IS NULL OR new.offered_fare < 100 THEN
    RAISE EXCEPTION 'Offer fare must be at least 100';
  END IF;
  SELECT * INTO v_booking FROM public.bookings WHERE id = new.booking_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Booking not found'; END IF;
  SELECT * INTO v_driver FROM public.drivers WHERE id = v_user FOR UPDATE;
  IF NOT FOUND
    OR v_driver.verification_status <> 'approved'
    OR v_driver.is_available IS DISTINCT FROM true
    OR NOT public.driver_has_current_license(v_user)
    OR lower(v_driver.operating_state) IS DISTINCT FROM lower(v_booking.state)
    OR lower(v_driver.operating_city) IS DISTINCT FROM lower(v_booking.city)
  THEN
    RAISE EXCEPTION 'You are not eligible to offer on this booking or are outside its active operating area';
  END IF;
  IF new.vehicle_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.vehicles v
    WHERE v.id = new.vehicle_id AND v.driver_id = v_user
      AND v.verification_status = 'approved'
      AND public.vehicle_has_current_documents(v.id)
      AND v.vehicle_type = CASE lower(btrim(v_booking.vehicle_type))
        WHEN 'motorcycle' THEN 'motorcycle' WHEN 'van' THEN 'van'
        WHEN 'truck' THEN 'truck' WHEN 'car' THEN 'car'
        WHEN 'economy car' THEN 'car' WHEN 'comfort car' THEN 'car'
        WHEN 'executive car' THEN 'car' ELSE NULL END
  ) THEN
    RAISE EXCEPTION 'Select your own approved vehicle with current documents that matches this booking';
  END IF;
  IF v_booking.status <> 'pending' OR v_booking.customer_id = v_user THEN
    RAISE EXCEPTION 'This booking is no longer available for offers';
  END IF;
  IF v_booking.scheduled_at IS NOT NULL AND v_booking.scheduled_at < now() THEN
    RAISE EXCEPTION 'The scheduled pickup time has passed';
  END IF;
  IF v_booking.scheduled_at IS NOT NULL AND v_booking.scheduled_at > now() + interval '30 minutes' THEN
    RAISE EXCEPTION 'Scheduled requests become available to drivers 30 minutes before pickup';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.service_cities s
    WHERE lower(s.state) = lower(v_booking.state)
      AND lower(s.city) = lower(v_booking.city)
      AND s.country = 'Nigeria' AND s.is_active = true
  ) THEN
    RAISE EXCEPTION 'This booking location is not currently active';
  END IF;
  new.status := 'pending';
  RETURN new;
END;
$function$;