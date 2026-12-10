CREATE UNIQUE INDEX IF NOT EXISTS driver_offers_one_per_driver_booking
ON public.driver_offers (booking_id, driver_id);

CREATE OR REPLACE FUNCTION public.driver_set_availability(p_available boolean)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid;
BEGIN
  v_uid := auth.uid();

  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'You must be signed in';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.drivers d
    WHERE d.id = v_uid
      AND d.verification_status = 'approved'
  ) THEN
    RAISE EXCEPTION 'Only approved drivers can change availability';
  END IF;

  IF p_available AND NOT EXISTS (
    SELECT 1 FROM public.vehicles v WHERE v.driver_id = v_uid
  ) THEN
    RAISE EXCEPTION 'Register a vehicle before going online';
  END IF;

  IF p_available AND EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.driver_id = v_uid
      AND b.status IN ('accepted','in_progress')
  ) THEN
    RAISE EXCEPTION 'Complete your active trip before going online for new bookings';
  END IF;

  UPDATE public.drivers
     SET is_available = p_available
   WHERE id = v_uid;

  RETURN jsonb_build_object('driver_id',v_uid,'is_available',p_available);
END;
$function$;

REVOKE ALL ON FUNCTION public.driver_set_availability(boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_set_availability(boolean) TO authenticated;

