
CREATE OR REPLACE FUNCTION public.guard_booking_verified_documents()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  v_vehicle public.vehicles%rowtype;
BEGIN
  IF NEW.status = 'accepted' THEN
    IF NEW.driver_id IS NULL OR NEW.vehicle_id IS NULL THEN
      RAISE EXCEPTION 'An accepted trip must have both an assigned driver and vehicle.';
    END IF;

    IF NOT public.driver_has_current_license(NEW.driver_id) THEN
      RAISE EXCEPTION 'The assigned driver licence is expired or awaiting approval.';
    END IF;

    SELECT * INTO v_vehicle
    FROM public.vehicles v
    WHERE v.id = NEW.vehicle_id
    FOR SHARE;

    IF NOT FOUND
       OR v_vehicle.driver_id IS DISTINCT FROM NEW.driver_id
       OR v_vehicle.verification_status IS DISTINCT FROM 'approved'
       OR NOT public.vehicle_has_current_documents(NEW.vehicle_id) THEN
      RAISE EXCEPTION 'The assigned vehicle is not owned by this driver, approved, and supported by current documents.';
    END IF;
  END IF;

  RETURN NEW;
END;
$function$;
