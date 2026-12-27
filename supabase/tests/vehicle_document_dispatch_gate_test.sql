\set ON_ERROR_STOP on
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE SCHEMA IF NOT EXISTS public;
CREATE TABLE public.vehicle_verification_documents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_id uuid NOT NULL,
  document_type text NOT NULL,
  review_status text NOT NULL,
  valid_until date,
  submitted_at timestamptz NOT NULL DEFAULT now()
);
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

DO $test$
DECLARE
  v_vehicle uuid := gen_random_uuid();
  v_today date := (now() AT TIME ZONE 'Africa/Lagos')::date;
BEGIN
  -- Missing roadworthiness evidence must fail closed.
  INSERT INTO public.vehicle_verification_documents(vehicle_id,document_type,review_status,valid_until)
  VALUES (v_vehicle,'vehicle_registration','approved',v_today+365),
         (v_vehicle,'insurance','approved',v_today+180);
  IF public.vehicle_has_current_documents(v_vehicle) THEN
    RAISE EXCEPTION 'FAIL: vehicle passed without roadworthiness evidence';
  END IF;

  INSERT INTO public.vehicle_verification_documents(vehicle_id,document_type,review_status,valid_until)
  VALUES (v_vehicle,'roadworthiness','pending',v_today+180);
  IF public.vehicle_has_current_documents(v_vehicle) THEN
    RAISE EXCEPTION 'FAIL: pending roadworthiness evidence passed';
  END IF;

  INSERT INTO public.vehicle_verification_documents(vehicle_id,document_type,review_status,valid_until)
  VALUES (v_vehicle,'roadworthiness','approved',v_today-1);
  IF public.vehicle_has_current_documents(v_vehicle) THEN
    RAISE EXCEPTION 'FAIL: expired latest roadworthiness evidence passed';
  END IF;

  INSERT INTO public.vehicle_verification_documents(vehicle_id,document_type,review_status,valid_until)
  VALUES (v_vehicle,'roadworthiness','approved',v_today+180);
  IF NOT public.vehicle_has_current_documents(v_vehicle) THEN
    RAISE EXCEPTION 'FAIL: complete set of current approved documents did not pass';
  END IF;

  -- A newer pending replacement must supersede an older approved certificate.
  INSERT INTO public.vehicle_verification_documents(vehicle_id,document_type,review_status,valid_until,submitted_at)
  VALUES (v_vehicle,'roadworthiness','pending',v_today+200,now()+interval '1 second');
  IF public.vehicle_has_current_documents(v_vehicle) THEN
    RAISE EXCEPTION 'FAIL: older approved evidence overrode newer pending replacement';
  END IF;
END;
$test$;

SELECT 'vehicle document dispatch gate tests passed' AS result;
