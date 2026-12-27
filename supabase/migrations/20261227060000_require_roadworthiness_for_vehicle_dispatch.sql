-- A vehicle must have current, approved registration, insurance and roadworthiness evidence.
-- This intentionally closes the legacy exception that treated a missing roadworthiness
-- record as acceptable. Apply only after review; do not run against production during validation.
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
        AND (l.valid_until IS NULL OR l.valid_until > ((now() AT TIME ZONE 'Africa/Lagos')::date))
      FROM latest l WHERE l.document_type = 'vehicle_registration'
    ), false)
    AND COALESCE((
      SELECT l.review_status = 'approved'
        AND l.valid_until IS NOT NULL
        AND l.valid_until > ((now() AT TIME ZONE 'Africa/Lagos')::date)
      FROM latest l WHERE l.document_type = 'insurance'
    ), false)
    AND COALESCE((
      SELECT l.review_status = 'approved'
        AND l.valid_until IS NOT NULL
        AND l.valid_until > ((now() AT TIME ZONE 'Africa/Lagos')::date)
      FROM latest l WHERE l.document_type = 'roadworthiness'
    ), false);
$function$;

REVOKE ALL ON FUNCTION public.vehicle_has_current_documents(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vehicle_has_current_documents(uuid) TO authenticated;
