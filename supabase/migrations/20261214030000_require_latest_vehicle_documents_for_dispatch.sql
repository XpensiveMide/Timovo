CREATE OR REPLACE FUNCTION public.vehicle_has_current_documents(p_vehicle_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
  WITH latest AS (
    SELECT DISTINCT ON (d.document_type)
      d.document_type, d.review_status, d.valid_until
    FROM public.vehicle_verification_documents d
    WHERE d.vehicle_id = p_vehicle_id
      AND d.document_type IN ('vehicle_registration','insurance','roadworthiness')
    ORDER BY d.document_type, d.submitted_at DESC, d.id DESC
  )
  SELECT
    COALESCE((
      SELECT l.review_status = 'approved'
        AND (l.valid_until IS NULL OR l.valid_until >= ((now() AT TIME ZONE 'Africa/Lagos')::date))
      FROM latest l WHERE l.document_type = 'vehicle_registration'
    ), false)
    AND COALESCE((
      SELECT l.review_status = 'approved'
        AND l.valid_until IS NOT NULL
        AND l.valid_until >= ((now() AT TIME ZONE 'Africa/Lagos')::date)
      FROM latest l WHERE l.document_type = 'insurance'
    ), false)
    AND COALESCE((
      SELECT l.review_status = 'approved'
        AND l.valid_until IS NOT NULL
        AND l.valid_until >= ((now() AT TIME ZONE 'Africa/Lagos')::date)
      FROM latest l WHERE l.document_type = 'roadworthiness'
    ), NOT EXISTS (
      SELECT 1 FROM public.vehicle_verification_documents d
      WHERE d.vehicle_id = p_vehicle_id AND d.document_type = 'roadworthiness'
    ));
$function$;

CREATE OR REPLACE FUNCTION public.admin_review_vehicle_document(
  p_document_id uuid,
  p_status text,
  p_admin_note text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  v_admin uuid := auth.uid();
  v_document public.vehicle_verification_documents%rowtype;
BEGIN
  PERFORM public.assert_admin_mfa();
  IF v_admin IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.admin_users a WHERE a.user_id = v_admin
  ) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;
  IF p_status IS NULL OR p_status NOT IN ('approved','rejected') THEN
    RAISE EXCEPTION 'Review status must be approved or rejected';
  END IF;

  SELECT * INTO v_document
  FROM public.vehicle_verification_documents
  WHERE id = p_document_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Vehicle document not found'; END IF;
  IF v_document.review_status IS DISTINCT FROM 'pending' THEN
    RAISE EXCEPTION 'This vehicle document has already been reviewed. Refresh the queue and request a replacement if needed.';
  END IF;

  PERFORM 1 FROM public.drivers WHERE id = v_document.driver_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'The document owner is no longer a registered driver'; END IF;
  PERFORM 1 FROM public.vehicles
  WHERE id = v_document.vehicle_id AND driver_id = v_document.driver_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'The document is not attached to a vehicle owned by this driver'; END IF;

  IF EXISTS (
    SELECT 1 FROM public.vehicle_verification_documents newer
    WHERE newer.vehicle_id = v_document.vehicle_id
      AND newer.document_type = v_document.document_type
      AND (newer.submitted_at, newer.id) > (v_document.submitted_at, v_document.id)
  ) THEN
    RAISE EXCEPTION 'A newer replacement has been submitted. Only the latest document can be reviewed.';
  END IF;

  IF p_status = 'approved'
    AND v_document.document_type IN ('insurance','roadworthiness')
    AND (v_document.valid_until IS NULL OR v_document.valid_until < ((now() AT TIME ZONE 'Africa/Lagos')::date)) THEN
    RAISE EXCEPTION 'This document is expired or has no expiry date. Ask the driver to upload a current replacement.';
  END IF;
  IF p_status = 'approved'
    AND v_document.valid_until IS NOT NULL
    AND v_document.valid_until < ((now() AT TIME ZONE 'Africa/Lagos')::date) THEN
    RAISE EXCEPTION 'An expired document cannot be approved';
  END IF;

  IF p_status = 'rejected'
    AND v_document.document_type IN ('vehicle_registration','insurance','roadworthiness')
    AND EXISTS (
      SELECT 1 FROM public.bookings b
      WHERE b.vehicle_id = v_document.vehicle_id
        AND b.status IN ('accepted','arrived','in_progress')
    ) THEN
    RAISE EXCEPTION 'This vehicle is assigned to an active trip. Finish the trip before rejecting its safety documents.';
  END IF;

  UPDATE public.vehicle_verification_documents
  SET review_status = p_status,
      review_note = nullif(btrim(p_admin_note),''),
      reviewed_at = now(),
      reviewed_by = v_admin
  WHERE id = p_document_id
  RETURNING * INTO v_document;

  IF p_status = 'rejected'
    AND v_document.document_type IN ('vehicle_registration','insurance','roadworthiness') THEN
    UPDATE public.vehicles
    SET verification_status = 'pending',
        review_note = 'A required vehicle document was rejected. Upload a valid replacement for review.',
        reviewed_at = now(),
        reviewed_by = v_admin,
        verified_at = null
    WHERE id = v_document.vehicle_id
      AND verification_status = 'approved';
    UPDATE public.drivers
    SET is_available = false
    WHERE id = v_document.driver_id
      AND verification_status = 'approved';
  END IF;

  RETURN jsonb_build_object(
    'document_id',v_document.id,
    'vehicle_id',v_document.vehicle_id,
    'review_status',v_document.review_status
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.vehicle_has_current_documents(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vehicle_has_current_documents(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_review_vehicle_document(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_review_vehicle_document(uuid,text,text) TO authenticated;
