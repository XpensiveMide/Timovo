CREATE OR REPLACE FUNCTION public.clear_completed_trip_location()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
BEGIN
  IF NEW.status NOT IN ('accepted','arrived','in_progress') THEN
    DELETE FROM public.driver_locations
    WHERE booking_id = NEW.id;

    UPDATE private.timovo_trip_share_tokens
    SET revoked_at = pg_catalog.now()
    WHERE booking_id = NEW.id
      AND revoked_at IS NULL;
  END IF;
  RETURN NEW;
END;
$function$;