CREATE OR REPLACE FUNCTION public.assert_admin_mfa()
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
BEGIN
  IF v_user IS NULL OR coalesce(auth.jwt()->>'aal','aal1') <> 'aal2' THEN
    RAISE EXCEPTION 'Administrator MFA verification required' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.admin_users a WHERE a.user_id = v_user
  ) THEN
    RAISE EXCEPTION 'Administrator access required' USING ERRCODE = '42501';
  END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.assert_admin_mfa() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assert_admin_mfa() TO authenticated;

DO $migration$
DECLARE
  f record;
  v_definition text;
BEGIN
  FOR f IN
    SELECT p.oid, p.proname
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.prosecdef
      AND p.proname IN (
        'admin_get_driver_recruitment_contact',
        'admin_review_trip_safety_report',
        'admin_review_vehicle',
        'admin_review_vehicle_document',
        'admin_set_driver_verification',
        'admin_set_service_city_active'
      )
  LOOP
    v_definition := pg_get_functiondef(f.oid);
    IF position('assert_admin_mfa' IN v_definition) = 0 THEN
      v_definition := regexp_replace(
        v_definition,
        '(\mBEGIN\M)',
        'BEGIN PERFORM public.assert_admin_mfa();',
        'i'
      );
      IF position('assert_admin_mfa' IN v_definition) = 0 THEN
        RAISE EXCEPTION 'Could not insert MFA guard into %', f.proname;
      END IF;
      EXECUTE v_definition;
    END IF;
  END LOOP;
END;
$migration$;