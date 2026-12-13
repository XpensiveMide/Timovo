-- Ensure precise driver location is removed whenever a driver is taken offline
-- or their approval is revoked, including administrator and automated changes.
CREATE OR REPLACE FUNCTION public.clear_driver_presence_when_unavailable()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  IF NEW.is_available IS DISTINCT FROM TRUE
     OR NEW.verification_status IS DISTINCT FROM 'approved' THEN
    DELETE FROM public.driver_presence
    WHERE driver_id = NEW.id;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_clear_driver_presence_when_unavailable ON public.drivers;
CREATE TRIGGER trg_clear_driver_presence_when_unavailable
AFTER UPDATE OF is_available, verification_status ON public.drivers
FOR EACH ROW
WHEN (
  OLD.is_available IS DISTINCT FROM NEW.is_available
  OR OLD.verification_status IS DISTINCT FROM NEW.verification_status
)
EXECUTE FUNCTION public.clear_driver_presence_when_unavailable();

REVOKE ALL ON FUNCTION public.clear_driver_presence_when_unavailable()
FROM PUBLIC, anon, authenticated, service_role;
