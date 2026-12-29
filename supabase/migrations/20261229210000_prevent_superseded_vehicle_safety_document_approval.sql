-- Vehicle review must not approve a superseded safety document.
-- The existing review RPC locks the driver and vehicle before its UPDATE.
-- This final trigger reads latest evidence after those parent locks.
CREATE OR REPLACE FUNCTION private.timovo_prevent_superseded_vehicle_document_approval()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $function$
BEGIN
  IF NEW.review_status = 'approved'
     AND OLD.review_status IS DISTINCT FROM 'approved'
     AND NEW.document_type IN ('vehicle_registration','insurance','roadworthiness')
     AND EXISTS (
       SELECT 1 FROM public.vehicle_verification_documents newer
       WHERE newer.vehicle_id = NEW.vehicle_id
         AND newer.document_type = NEW.document_type
         AND (newer.submitted_at,newer.id) > (NEW.submitted_at,NEW.id)
     ) THEN
    RAISE EXCEPTION 'A newer vehicle safety document exists. Only the latest submission can be approved.';
  END IF;
  RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION private.timovo_prevent_superseded_vehicle_document_approval() FROM PUBLIC,anon,authenticated;
DROP TRIGGER IF EXISTS timovo_prevent_superseded_vehicle_document_approval ON public.vehicle_verification_documents;
CREATE TRIGGER timovo_prevent_superseded_vehicle_document_approval
BEFORE UPDATE OF review_status ON public.vehicle_verification_documents
FOR EACH ROW EXECUTE FUNCTION private.timovo_prevent_superseded_vehicle_document_approval();
