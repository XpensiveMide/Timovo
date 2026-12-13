CREATE OR REPLACE FUNCTION public.driver_update_trip_status(p_booking_id uuid, p_next_status text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_driver_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
BEGIN
  IF v_driver_id IS NULL THEN
    RAISE EXCEPTION 'Sign in as the assigned driver to update this trip';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.admin_users a WHERE a.user_id = v_driver_id
  ) THEN
    RAISE EXCEPTION 'Administrator accounts cannot update driver trip status';
  END IF;

  IF p_next_status IS NULL OR p_next_status NOT IN ('arrived','in_progress','completed') THEN
    RAISE EXCEPTION 'Invalid trip update';
  END IF;

  SELECT * INTO v_booking
  FROM public.bookings
  WHERE id = p_booking_id
  FOR UPDATE;

  IF NOT FOUND OR v_booking.driver_id IS DISTINCT FROM v_driver_id THEN
    RAISE EXCEPTION 'This trip is not assigned to your driver account';
  END IF;

  IF p_next_status = 'arrived' AND v_booking.status <> 'accepted' THEN
    RAISE EXCEPTION 'You can mark arrival only after the trip is accepted';
  ELSIF p_next_status = 'in_progress' AND v_booking.status <> 'arrived' THEN
    RAISE EXCEPTION 'Mark arrival before starting the trip';
  ELSIF p_next_status = 'completed' AND v_booking.status <> 'in_progress' THEN
    RAISE EXCEPTION 'Only an active trip can be completed';
  END IF;

  IF p_next_status = 'in_progress' THEN
    SELECT * INTO v_driver
    FROM public.drivers d
    WHERE d.id = v_driver_id
    FOR SHARE;

    IF NOT FOUND
      OR v_driver.verification_status <> 'approved'
      OR NOT public.driver_has_current_license(v_driver_id)
    THEN
      RAISE EXCEPTION 'Your driver approval or licence is no longer current. Contact TIMOVO support before starting this trip.';
    END IF;

    IF v_booking.vehicle_id IS NULL OR NOT EXISTS (
      SELECT 1
      FROM public.vehicles v
      WHERE v.id = v_booking.vehicle_id
        AND v.driver_id = v_driver_id
        AND v.verification_status = 'approved'
        AND public.vehicle_has_current_documents(v.id)
    ) THEN
      RAISE EXCEPTION 'The vehicle assigned to this trip is no longer approved or its documents are no longer current. Do not start this trip.';
    END IF;
  END IF;

  PERFORM pg_catalog.set_config('timovo.accept_offer','on',true);

  IF p_next_status = 'arrived' THEN
    UPDATE public.bookings
    SET status = 'arrived', driver_arrived_at = pg_catalog.now()
    WHERE id = p_booking_id;
  ELSIF p_next_status = 'in_progress' THEN
    UPDATE public.bookings
    SET status = 'in_progress', trip_started_at = pg_catalog.now()
    WHERE id = p_booking_id;
  ELSE
    UPDATE public.bookings
    SET status = 'completed', trip_completed_at = pg_catalog.now()
    WHERE id = p_booking_id;
  END IF;

  RETURN jsonb_build_object('booking_id',p_booking_id,'status',p_next_status);
END;
$function$;
