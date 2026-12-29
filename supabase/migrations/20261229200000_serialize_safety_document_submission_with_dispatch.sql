-- Serialize eligibility-changing document submissions with offer acceptance.
-- Acceptance already locks the driver row before reading latest document evidence.
-- Lock the same row before a new pending document becomes visible. If acceptance
-- won the race, defer safety-document replacement until the assigned trip ends.
CREATE OR REPLACE FUNCTION private.timovo_serialize_safety_document_submission()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $function$
DECLARE
  v_driver_id uuid := NEW.driver_id;
BEGIN
  IF TG_OP <> 'INSERT' THEN
    RETURN NEW;
  END IF;

  IF (TG_TABLE_NAME = 'driver_verification_documents'
      AND NEW.document_type = 'drivers_license')
     OR (TG_TABLE_NAME = 'vehicle_verification_documents'
      AND NEW.document_type IN ('vehicle_registration','insurance','roadworthiness')) THEN

    PERFORM 1 FROM public.drivers d
    WHERE d.id = v_driver_id
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'The document owner is no longer a registered driver';
    END IF;

    IF TG_TABLE_NAME = 'driver_verification_documents' THEN
      IF EXISTS (
        SELECT 1 FROM public.bookings b
        WHERE b.driver_id = v_driver_id
          AND b.status IN ('accepted','arrived','in_progress')
      ) THEN
        RAISE EXCEPTION 'A safety document replacement cannot be submitted while the driver has an assigned trip. Contact TIMOVO support if urgent.';
      END IF;
    ELSE
      IF EXISTS (
        SELECT 1 FROM public.bookings b
        WHERE b.vehicle_id = NEW.vehicle_id
          AND b.status IN ('accepted','arrived','in_progress')
      ) THEN
        RAISE EXCEPTION 'A safety document replacement cannot be submitted while this vehicle has an assigned trip. Contact TIMOVO support if urgent.';
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.timovo_serialize_safety_document_submission() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS zz_timovo_serialize_driver_safety_document_submission ON public.driver_verification_documents;
CREATE TRIGGER zz_timovo_serialize_driver_safety_document_submission
BEFORE INSERT ON public.driver_verification_documents
FOR EACH ROW EXECUTE FUNCTION private.timovo_serialize_safety_document_submission();

DROP TRIGGER IF EXISTS zz_timovo_serialize_vehicle_safety_document_submission ON public.vehicle_verification_documents;
CREATE TRIGGER zz_timovo_serialize_vehicle_safety_document_submission
BEFORE INSERT ON public.vehicle_verification_documents
FOR EACH ROW EXECUTE FUNCTION private.timovo_serialize_safety_document_submission();
