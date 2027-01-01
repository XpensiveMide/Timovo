CREATE OR REPLACE FUNCTION public.driver_has_current_driver_documents(p_driver_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
  WITH latest AS (
    SELECT DISTINCT ON (d.document_type)
      d.document_type, d.review_status, d.valid_until
    FROM public.driver_verification_documents d
    WHERE d.driver_id = p_driver_id
      AND d.document_type IN ('identity','drivers_license')
    ORDER BY d.document_type, d.submitted_at DESC, d.id DESC
  )
  SELECT
    COALESCE((
      SELECT l.review_status = 'approved'
        AND (l.valid_until IS NULL OR l.valid_until >= ((now() AT TIME ZONE 'Africa/Lagos')::date))
      FROM latest l WHERE l.document_type = 'identity'
    ), false)
    AND COALESCE((
      SELECT l.review_status = 'approved'
        AND l.valid_until IS NOT NULL
        AND l.valid_until >= ((now() AT TIME ZONE 'Africa/Lagos')::date)
      FROM latest l WHERE l.document_type = 'drivers_license'
    ), false);
$function$;

-- Keep the established helper signature so every existing dispatch and trip RPC
-- automatically inherits the stronger identity + current-licence requirement.
CREATE OR REPLACE FUNCTION public.driver_has_current_license(p_driver_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
  SELECT public.driver_has_current_driver_documents(p_driver_id);
$function$;

COMMENT ON FUNCTION public.driver_has_current_license(uuid) IS
'Compatibility helper: returns true only when the latest identity document is approved and unexpired if it has an expiry date, and the latest driver licence is approved and unexpired. Used by driver availability, dispatch, offer, and trip guards.';
