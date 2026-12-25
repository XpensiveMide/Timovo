\set ON_ERROR_STOP on
DO $check$
DECLARE
  v_rls boolean;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM storage.buckets
    WHERE id='service-area-compliance-evidence'
      AND public=false
      AND file_size_limit=10485760
      AND allowed_mime_types @> ARRAY[
        'application/pdf','image/jpeg','image/png','image/heic','image/heif'
      ]::text[]
  ) THEN
    RAISE EXCEPTION 'Private compliance evidence bucket settings are incomplete';
  END IF;

  SELECT c.relrowsecurity INTO v_rls
  FROM pg_class c WHERE c.oid='storage.objects'::regclass;
  IF v_rls IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'Storage objects RLS must remain enabled';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='storage' AND tablename='objects'
      AND policyname='TIMOVO compliance evidence admin upload'
      AND cmd='INSERT' AND roles @> ARRAY['authenticated']::name[]
      AND with_check ILIKE '%timovo_compliance_evidence_admin_access%'
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='storage' AND tablename='objects'
      AND policyname='TIMOVO compliance evidence admin read'
      AND cmd='SELECT' AND roles @> ARRAY['authenticated']::name[]
      AND qual ILIKE '%timovo_compliance_evidence_admin_access%'
  ) THEN
    RAISE EXCEPTION 'MFA administrator-only compliance evidence upload/read policies are missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='storage' AND tablename='objects'
      AND policyname='TIMOVO compliance evidence restrict all access'
      AND permissive='RESTRICTIVE' AND cmd='ALL'
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='storage' AND tablename='objects'
      AND policyname='TIMOVO compliance evidence immutable updates'
      AND permissive='RESTRICTIVE' AND cmd='UPDATE'
      AND qual ILIKE '%bucket_id <>%' AND with_check ILIKE '%bucket_id <>%'
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='storage' AND tablename='objects'
      AND policyname='TIMOVO compliance evidence immutable deletes'
      AND permissive='RESTRICTIVE' AND cmd='DELETE'
      AND qual ILIKE '%bucket_id <>%'
  ) THEN
    RAISE EXCEPTION 'Compliance evidence must be restricted and immutable for authenticated users';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='storage' AND tablename='objects'
      AND permissive='RESTRICTIVE' AND cmd='ALL'
      AND policyname='timovo_require_active_auth_session'
  ) THEN
    RAISE EXCEPTION 'The existing global active-session Storage guard must remain installed';
  END IF;

  IF to_regclass('public.service_area_compliance_events') IS NULL
     OR to_regprocedure('private.timovo_compliance_check_is_current(jsonb,uuid,text,text)') IS NULL
     OR to_regprocedure('private.timovo_service_area_compliance_snapshot(uuid,text)') IS NULL
     OR to_regprocedure('private.timovo_driver_has_compliant_online_service(uuid,text,text)') IS NULL
     OR to_regprocedure('private.timovo_guard_trip_start_service_area()') IS NULL THEN
    RAISE EXCEPTION 'Evidence-backed compliance functions or audit history are missing';
  END IF;

  SELECT c.relrowsecurity INTO v_rls
  FROM pg_class c WHERE c.oid='public.service_area_compliance_events'::regclass;
  IF v_rls IS DISTINCT FROM true
     OR has_table_privilege('anon','public.service_area_compliance_events','SELECT')
     OR has_table_privilege('authenticated','public.service_area_compliance_events','SELECT')
     OR has_table_privilege('authenticated','public.service_area_compliance_events','INSERT')
     OR has_table_privilege('authenticated','public.service_area_compliance_events','UPDATE')
     OR has_table_privilege('authenticated','public.service_area_compliance_events','DELETE') THEN
    RAISE EXCEPTION 'Compliance audit history must be private and inaccessible directly to app roles';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid='public.drivers'::regclass
      AND tgname='timovo_guard_driver_online_compliance' AND NOT tgisinternal
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid='public.bookings'::regclass
      AND tgname='timovo_guard_trip_start_service_area' AND NOT tgisinternal
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid='public.driver_offers'::regclass
      AND tgname='timovo_guard_driver_offer_service_area' AND NOT tgisinternal
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid='public.bookings'::regclass
      AND tgname='timovo_guard_booking_assignment_service_area' AND NOT tgisinternal
  ) THEN
    RAISE EXCEPTION 'One or more city/service dispatch checkpoint triggers are missing';
  END IF;

  IF has_function_privilege('anon','public.admin_upsert_service_area_compliance(uuid,text,jsonb,text)','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.admin_upsert_service_area_compliance(uuid,text,jsonb,text)','EXECUTE')
     OR has_function_privilege('authenticated','private.timovo_compliance_check_is_current(jsonb,uuid,text,text)','EXECUTE')
     OR has_function_privilege('anon','private.timovo_compliance_check_is_current(jsonb,uuid,text,text)','EXECUTE') THEN
    RAISE EXCEPTION 'Compliance review RPC or internal helper privileges are incorrect';
  END IF;
END
$check$;
SELECT 'TIMOVO compliance evidence schema assertions passed.' AS result;
