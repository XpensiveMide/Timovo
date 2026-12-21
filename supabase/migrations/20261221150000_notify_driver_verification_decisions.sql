-- Notify drivers when administrators decide vehicle documents,
-- vehicle verification, or the overall driver application.
-- Notifications contain review guidance only, never private document URLs.

CREATE OR REPLACE FUNCTION public.notify_driver_vehicle_document_review()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
BEGIN
  IF NEW.review_status IS DISTINCT FROM OLD.review_status
     AND NEW.review_status IN ('approved', 'rejected') THEN
    INSERT INTO public.notifications
      (user_id, notification_type, title, body)
    VALUES (
      NEW.driver_id,
      'vehicle_document_' || NEW.review_status,
      CASE
        WHEN NEW.review_status = 'approved' THEN 'Vehicle document approved'
        ELSE 'Vehicle document needs attention'
      END,
      pg_catalog.initcap(pg_catalog.replace(NEW.document_type, '_', ' ')) ||
      CASE
        WHEN NEW.review_status = 'approved' THEN ' was approved.'
        ELSE ' was not approved. ' ||
          COALESCE(
            NULLIF(pg_catalog.left(pg_catalog.btrim(NEW.review_note), 500), ''),
            'Please upload a clearer or corrected replacement.'
          )
      END
    );
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_driver_vehicle_document_review() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_notify_driver_vehicle_document_review
  ON public.vehicle_verification_documents;
CREATE TRIGGER trg_notify_driver_vehicle_document_review
AFTER UPDATE OF review_status ON public.vehicle_verification_documents
FOR EACH ROW
EXECUTE FUNCTION public.notify_driver_vehicle_document_review();


CREATE OR REPLACE FUNCTION public.notify_driver_vehicle_verification_decision()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
BEGIN
  IF NEW.verification_status IS DISTINCT FROM OLD.verification_status
     AND NEW.verification_status IN ('approved', 'rejected') THEN
    INSERT INTO public.notifications
      (user_id, notification_type, title, body)
    VALUES (
      NEW.driver_id,
      'vehicle_verification_' || NEW.verification_status,
      CASE
        WHEN NEW.verification_status = 'approved' THEN 'Vehicle approved'
        ELSE 'Vehicle needs changes'
      END,
      CASE
        WHEN NEW.verification_status = 'approved' THEN
          'Your vehicle details and required documents have been approved. You can go online when all other driver requirements are current.'
        ELSE
          'Your vehicle was not approved. ' ||
          COALESCE(
            NULLIF(pg_catalog.left(pg_catalog.btrim(NEW.review_note), 500), ''),
            'Review the vehicle details and required documents, correct any issues, and resubmit.'
          )
      END
    );
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_driver_vehicle_verification_decision() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_notify_driver_vehicle_verification_decision
  ON public.vehicles;
CREATE TRIGGER trg_notify_driver_vehicle_verification_decision
AFTER UPDATE OF verification_status ON public.vehicles
FOR EACH ROW
EXECUTE FUNCTION public.notify_driver_vehicle_verification_decision();


CREATE OR REPLACE FUNCTION public.notify_driver_application_decision()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
BEGIN
  IF NEW.verification_status IS DISTINCT FROM OLD.verification_status
     AND NEW.verification_status IN ('approved', 'rejected') THEN
    INSERT INTO public.notifications
      (user_id, notification_type, title, body)
    VALUES (
      NEW.id,
      'driver_application_' || NEW.verification_status,
      CASE
        WHEN NEW.verification_status = 'approved' THEN 'Driver application approved'
        ELSE 'Driver application needs attention'
      END,
      CASE
        WHEN NEW.verification_status = 'approved' THEN
          'Your driver application has been approved. You must still have a current approved licence, approved vehicle and required documents, complete your vehicle access details, and meet location requirements before receiving trip requests.'
        ELSE
          'Your driver application was not approved. Contact TIMOVO support for guidance on the next steps.'
      END
    );
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_driver_application_decision() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_notify_driver_application_decision ON public.drivers;
CREATE TRIGGER trg_notify_driver_application_decision
AFTER UPDATE OF verification_status ON public.drivers
FOR EACH ROW
EXECUTE FUNCTION public.notify_driver_application_decision();
