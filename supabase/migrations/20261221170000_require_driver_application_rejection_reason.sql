-- Require a recorded explanation for driver application rejections.
-- Keep the legacy two-argument RPC for approvals, but block reason-free rejection.

ALTER TABLE public.drivers
  ADD COLUMN IF NOT EXISTS application_review_note text,
  ADD COLUMN IF NOT EXISTS application_reviewed_at timestamptz,
  ADD COLUMN IF NOT EXISTS application_reviewed_by uuid;

DO $constraint$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.drivers'::regclass
      AND conname = 'drivers_application_review_note_length'
  ) THEN
    ALTER TABLE public.drivers
      ADD CONSTRAINT drivers_application_review_note_length
      CHECK (
        application_review_note IS NULL
        OR char_length(application_review_note) BETWEEN 5 AND 500
      );
  END IF;
END;
$constraint$;

CREATE OR REPLACE FUNCTION public.admin_review_driver_application(
  p_driver_id uuid,
  p_status text,
  p_review_note text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  v_admin_id uuid := auth.uid();
  v_note text := NULLIF(pg_catalog.btrim(p_review_note), '');
  v_result jsonb;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE = '42501';
  END IF;

  PERFORM public.assert_admin_mfa();

  IF v_admin_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.admin_users a WHERE a.user_id = v_admin_id
  ) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;

  IF p_status IS NULL OR p_status NOT IN ('approved','rejected') THEN
    RAISE EXCEPTION 'Status must be approved or rejected';
  END IF;

  IF p_status = 'rejected' AND (
    v_note IS NULL OR char_length(v_note) < 5 OR char_length(v_note) > 500
  ) THEN
    RAISE EXCEPTION 'A rejection reason of 5 to 500 characters is required';
  END IF;

  IF p_status = 'approved' THEN
    v_note := NULL;
  END IF;

  PERFORM 1 FROM public.drivers WHERE id = p_driver_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Driver application not found';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.driver_id = p_driver_id
      AND b.status IN ('accepted','arrived','in_progress')
  ) THEN
    RAISE EXCEPTION 'Finish the active trip before changing driver verification. Live trip tracking must remain uninterrupted.';
  END IF;

  IF p_status = 'approved' THEN
    IF NOT EXISTS (
      SELECT 1
      FROM public.driver_verification_documents d
      WHERE d.driver_id = p_driver_id
        AND d.document_type = 'identity'
        AND d.review_status = 'approved'
        AND d.id = (
          SELECT latest.id
          FROM public.driver_verification_documents latest
          WHERE latest.driver_id = p_driver_id
            AND latest.document_type = 'identity'
          ORDER BY latest.submitted_at DESC, latest.id DESC
          LIMIT 1
        )
    ) THEN
      RAISE EXCEPTION 'Cannot approve driver until the latest identity document is approved';
    END IF;

    IF NOT public.driver_has_current_license(p_driver_id) THEN
      RAISE EXCEPTION 'Cannot approve driver until the latest driver licence is approved and current';
    END IF;
  END IF;

  UPDATE public.drivers
  SET verification_status = p_status,
      is_available = false,
      application_review_note = v_note,
      application_reviewed_at = pg_catalog.now(),
      application_reviewed_by = v_admin_id
  WHERE id = p_driver_id
  RETURNING jsonb_build_object(
    'driver_id', id,
    'verification_status', verification_status,
    'is_available', is_available,
    'application_reviewed_at', application_reviewed_at
  ) INTO v_result;

  RETURN v_result;
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_review_driver_application(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_review_driver_application(uuid,text,text) TO authenticated, service_role;

-- Preserve the established RPC for older clients that approve applications.
-- Reason-free rejection through the legacy RPC is explicitly refused.
CREATE OR REPLACE FUNCTION public.admin_set_driver_verification(
  p_driver_id uuid,
  p_status text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
BEGIN
  IF p_status = 'rejected' THEN
    RAISE EXCEPTION 'A written rejection reason is required. Use the driver application review form.';
  END IF;
  RETURN public.admin_review_driver_application(p_driver_id, p_status, NULL);
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_set_driver_verification(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_driver_verification(uuid,text) TO authenticated, service_role;

-- The notification includes the saved reason, never private document metadata.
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
          'Your driver application was not approved. Reason: ' ||
          COALESCE(
            NULLIF(pg_catalog.left(pg_catalog.btrim(NEW.application_review_note), 500), ''),
            'Please contact TIMOVO support for guidance.'
          ) ||
          ' Correct the issue and contact TIMOVO support if you need help with resubmission.'
      END
    );
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_driver_application_decision() FROM PUBLIC, anon, authenticated;
