-- Route driver-document reviews through an MFA-checked administrator RPC.
-- Remove direct UPDATE access so the review safeguards cannot be bypassed.

CREATE OR REPLACE FUNCTION public.admin_review_driver_document(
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
  v_document public.driver_verification_documents%rowtype;
BEGIN
  PERFORM public.assert_admin_mfa();

  IF v_admin IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.admin_users a WHERE a.user_id = v_admin
  ) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;

  IF p_status NOT IN ('approved','rejected') THEN
    RAISE EXCEPTION 'Review status must be approved or rejected';
  END IF;

  SELECT * INTO v_document
  FROM public.driver_verification_documents
  WHERE id = p_document_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Driver document not found';
  END IF;

  IF v_document.review_status <> 'pending' THEN
    RAISE EXCEPTION 'This document has already been reviewed. Refresh the queue.';
  END IF;

  PERFORM 1 FROM public.drivers
  WHERE id = v_document.driver_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The document owner is no longer a registered driver';
  END IF;

  IF p_status = 'approved'
    AND v_document.valid_until IS NOT NULL
    AND v_document.valid_until < ((now() AT TIME ZONE 'Africa/Lagos')::date) THEN
    RAISE EXCEPTION 'An expired document cannot be approved';
  END IF;

  IF p_status = 'approved'
    AND v_document.document_type = 'drivers_license'
    AND (v_document.valid_until IS NULL
      OR v_document.valid_until <= ((now() AT TIME ZONE 'Africa/Lagos')::date)) THEN
    RAISE EXCEPTION 'A current driver licence with a future expiry date is required';
  END IF;

  IF p_status = 'rejected'
    AND v_document.document_type IN ('identity','drivers_license')
    AND EXISTS (
      SELECT 1 FROM public.bookings b
      WHERE b.driver_id = v_document.driver_id
        AND b.status IN ('accepted','arrived','in_progress')
    ) THEN
    RAISE EXCEPTION 'This driver is assigned to an active trip. Finish the trip before rejecting identity or licence documents.';
  END IF;

  UPDATE public.driver_verification_documents
  SET review_status = p_status,
      review_note = nullif(btrim(p_admin_note), ''),
      reviewed_at = now(),
      reviewed_by = v_admin
  WHERE id = p_document_id
  RETURNING * INTO v_document;

  RETURN jsonb_build_object(
    'document_id', v_document.id,
    'driver_id', v_document.driver_id,
    'review_status', v_document.review_status
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_review_driver_document(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_review_driver_document(uuid,text,text) TO authenticated;

DROP POLICY IF EXISTS "Require MFA for administrator document updates" ON public.driver_verification_documents;
DROP POLICY IF EXISTS "Admins review driver verification documents" ON public.driver_verification_documents;
REVOKE UPDATE ON TABLE public.driver_verification_documents FROM authenticated;
