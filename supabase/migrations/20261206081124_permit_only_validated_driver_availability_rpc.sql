CREATE OR REPLACE FUNCTION public.protect_driver_sensitive_fields()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF auth.uid() IS NOT NULL
     AND NOT EXISTS (
       SELECT 1 FROM public.admin_users a WHERE a.user_id = auth.uid()
     )
  THEN
    IF NEW.id IS DISTINCT FROM OLD.id
       OR NEW.verification_status IS DISTINCT FROM OLD.verification_status
       OR NEW.created_at IS DISTINCT FROM OLD.created_at
       OR (
         NEW.is_available IS DISTINCT FROM OLD.is_available
         AND current_setting('timovo.driver_availability', true) IS DISTINCT FROM 'on'
       )
    THEN
      RAISE EXCEPTION 'Only TIMOVO administrators can change driver approval or protected driver fields';
    END IF;
  END IF;

  RETURN NEW;
END;
$function$;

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
    WHERE d.id = v_uid AND d.verification_status = 'approved'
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
    WHERE b.driver_id = v_uid AND b.status IN ('accepted','in_progress')
  ) THEN
    RAISE EXCEPTION 'Complete your active trip before going online for new bookings';
  END IF;

  PERFORM pg_catalog.set_config('timovo.driver_availability','on',true);

  UPDATE public.drivers SET is_available = p_available WHERE id = v_uid;

  RETURN jsonb_build_object('driver_id',v_uid,'is_available',p_available);
END;
$function$;

REVOKE ALL ON FUNCTION public.protect_driver_sensitive_fields() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.driver_set_availability(boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_set_availability(boolean) TO authenticated;

