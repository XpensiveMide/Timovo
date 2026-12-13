CREATE OR REPLACE FUNCTION public.driver_has_current_license(p_driver_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
  SELECT COALESCE((
    SELECT d.review_status = 'approved'
      AND d.valid_until >= ((now() AT TIME ZONE 'Africa/Lagos')::date)
    FROM public.driver_verification_documents d
    WHERE d.driver_id = p_driver_id
      AND d.document_type = 'drivers_license'
    ORDER BY d.submitted_at DESC, d.id DESC
    LIMIT 1
  ), false);
$function$;

CREATE OR REPLACE FUNCTION public.admin_set_driver_verification(p_driver_id uuid, p_status text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  v_admin_id uuid := auth.uid();
  v_result jsonb;
BEGIN
  PERFORM public.assert_admin_mfa();
  IF v_admin_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.admin_users a WHERE a.user_id = v_admin_id
  ) THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;
  IF p_status NOT IN ('approved','rejected') THEN
    RAISE EXCEPTION 'Status must be approved or rejected';
  END IF;

  PERFORM 1 FROM public.drivers WHERE id = p_driver_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Driver application not found'; END IF;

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
  ELSIF EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.driver_id = p_driver_id
      AND b.status IN ('accepted','arrived','in_progress')
  ) THEN
    RAISE EXCEPTION 'A driver assigned to an active trip cannot be rejected until the trip is finished';
  END IF;

  UPDATE public.drivers
  SET verification_status = p_status,
      is_available = false
  WHERE id = p_driver_id
  RETURNING jsonb_build_object(
    'driver_id',id,
    'verification_status',verification_status,
    'is_available',is_available
  ) INTO v_result;
  RETURN v_result;
END;
$function$;

REVOKE ALL ON FUNCTION public.driver_has_current_license(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_has_current_license(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_set_driver_verification(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_driver_verification(uuid,text) TO authenticated;
