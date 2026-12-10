CREATE OR REPLACE FUNCTION public.protect_driver_sensitive_fields()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF auth.uid() IS NOT NULL
     AND NOT EXISTS (
       SELECT 1
         FROM public.admin_users a
        WHERE a.user_id = auth.uid()
     )
  THEN
    IF NEW.id IS DISTINCT FROM OLD.id
       OR NEW.verification_status IS DISTINCT FROM OLD.verification_status
       OR NEW.is_available IS DISTINCT FROM OLD.is_available
       OR NEW.created_at IS DISTINCT FROM OLD.created_at
    THEN
      RAISE EXCEPTION 'Only TIMOVO administrators can change driver approval or availability';
    END IF;
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.protect_driver_sensitive_fields() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS protect_driver_sensitive_fields ON public.drivers;
CREATE TRIGGER protect_driver_sensitive_fields
BEFORE UPDATE ON public.drivers
FOR EACH ROW
EXECUTE FUNCTION public.protect_driver_sensitive_fields();

