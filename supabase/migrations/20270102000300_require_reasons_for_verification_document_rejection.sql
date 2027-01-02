-- Require an actionable reason whenever an administrator rejects identity or vehicle evidence.
-- This trigger is a database boundary: UI validation alone is not sufficient.
CREATE OR REPLACE FUNCTION private.timovo_require_verification_rejection_note()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_note text := nullif(btrim(NEW.review_note), '');
BEGIN
  IF NEW.review_status = 'rejected'
     AND OLD.review_status IS DISTINCT FROM 'rejected'
     AND (v_note IS NULL OR char_length(v_note) < 5 OR char_length(v_note) > 500) THEN
    RAISE EXCEPTION 'A rejection reason of 5 to 500 characters is required'
      USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.timovo_require_verification_rejection_note() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS require_driver_document_rejection_note
  ON public.driver_verification_documents;
CREATE TRIGGER require_driver_document_rejection_note
BEFORE UPDATE OF review_status, review_note
ON public.driver_verification_documents
FOR EACH ROW
EXECUTE FUNCTION private.timovo_require_verification_rejection_note();

DROP TRIGGER IF EXISTS require_vehicle_document_rejection_note
  ON public.vehicle_verification_documents;
CREATE TRIGGER require_vehicle_document_rejection_note
BEFORE UPDATE OF review_status, review_note
ON public.vehicle_verification_documents
FOR EACH ROW
EXECUTE FUNCTION private.timovo_require_verification_rejection_note();
