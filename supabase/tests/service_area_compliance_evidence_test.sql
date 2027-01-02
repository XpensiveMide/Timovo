\set ON_ERROR_STOP on
BEGIN;
DO $roles$ BEGIN CREATE ROLE authenticated; EXCEPTION WHEN duplicate_object THEN NULL; END $roles$;
DO $roles$ BEGIN CREATE ROLE anon; EXCEPTION WHEN duplicate_object THEN NULL; END $roles$;
CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE SCHEMA IF NOT EXISTS storage;
CREATE TABLE auth.users(id uuid primary key);
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$
 SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$
 SELECT coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb
$$;
CREATE OR REPLACE FUNCTION private.timovo_session_is_active() RETURNS boolean LANGUAGE sql STABLE AS $session$
 SELECT coalesce(current_setting('timovo.session_active',true),'false')='true'
$session$;
GRANT USAGE ON SCHEMA auth,private,storage TO authenticated;
CREATE TEMP TABLE evidence_test_ids(id uuid primary key);
CREATE TEMP TABLE evidence_test_other_city(id uuid primary key);
CREATE TEMP TABLE evidence_test_other_service(id uuid primary key);
CREATE TEMP TABLE evidence_test_wrong_key(id uuid primary key);
GRANT SELECT,INSERT ON evidence_test_ids,evidence_test_other_city,evidence_test_other_service,evidence_test_wrong_key TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid(),auth.jwt(),private.timovo_session_is_active() TO authenticated;
CREATE TABLE public.admin_users(user_id uuid primary key);
-- The storage RLS policy checks administrator membership as authenticated.
GRANT SELECT ON public.admin_users TO authenticated;
CREATE TABLE public.service_cities(id uuid primary key,country text not null);
CREATE TABLE public.service_area_compliance(
 id uuid primary key default gen_random_uuid(),
 service_city_id uuid not null references public.service_cities(id),
 service_mode text not null,
 checks jsonb not null,
 notes text not null default '',
 updated_by uuid references auth.users(id),
 updated_at timestamptz not null default now(),
 unique(service_city_id,service_mode)
);
CREATE TABLE public.service_area_compliance_audit(
 id uuid primary key default gen_random_uuid(),
 service_city_id uuid not null references public.service_cities(id),
 service_mode text not null,
 checks jsonb not null,
 notes text not null,
 changed_by uuid not null references auth.users(id),
 changed_at timestamptz not null default now()
);
CREATE TABLE storage.buckets(
 id text primary key,name text not null,public boolean not null default false,
 file_size_limit bigint,allowed_mime_types text[]
);
CREATE TABLE storage.objects(
 id uuid primary key default gen_random_uuid(),bucket_id text not null,name text not null,
 owner text,metadata jsonb not null default '{}'::jsonb
);
ALTER TABLE storage.objects ENABLE ROW LEVEL SECURITY;
GRANT SELECT,INSERT ON storage.objects TO authenticated;
INSERT INTO auth.users VALUES
 ('20000000-0000-4000-8000-000000000001'),
 ('30000000-0000-4000-8000-000000000001'),
 ('40000000-0000-4000-8000-000000000001');
INSERT INTO public.admin_users VALUES
 ('20000000-0000-4000-8000-000000000001'),
 ('30000000-0000-4000-8000-000000000001');
INSERT INTO public.service_cities VALUES('10000000-0000-4000-8000-000000000001','Nigeria');
\ir ../migrations/20261231330000_require_verified_service_area_evidence.sql

-- Private evidence metadata must never be directly readable or writable by clients.
DO $privilege_tests$ BEGIN
 IF has_table_privilege('authenticated','public.service_area_compliance_evidence','SELECT')
    OR has_table_privilege('authenticated','public.service_area_compliance_evidence','INSERT')
    OR has_table_privilege('authenticated','public.service_area_compliance_evidence','UPDATE')
    OR has_table_privilege('authenticated','public.service_area_compliance_evidence','DELETE')
    OR has_table_privilege('anon','public.service_area_compliance_evidence','SELECT')
    OR has_table_privilege('anon','public.service_area_compliance_evidence','INSERT')
    OR has_table_privilege('anon','public.service_area_compliance_evidence','UPDATE')
    OR has_table_privilege('anon','public.service_area_compliance_evidence','DELETE') THEN
  RAISE EXCEPTION 'Compliance evidence metadata must not be directly accessible to client roles';
 END IF;
 IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid='storage.objects'::regclass) THEN
  RAISE EXCEPTION 'Storage object RLS must remain enabled for compliance evidence';
 END IF;
 IF NOT EXISTS (
  SELECT 1 FROM storage.buckets
  WHERE id='service-area-compliance-evidence'
    AND public IS false
    AND file_size_limit=15728640
    AND allowed_mime_types=array['application/pdf','image/jpeg','image/png']::text[]
 ) THEN
  RAISE EXCEPTION 'Compliance evidence bucket must remain private with the approved MIME and 15 MB limits';
 END IF;
 IF has_function_privilege('anon',
   'public.admin_register_service_area_compliance_evidence(uuid,text,text,text,text,text,text,date,date)','EXECUTE')
    OR NOT has_function_privilege('authenticated',
   'public.admin_register_service_area_compliance_evidence(uuid,text,text,text,text,text,text,date,date)','EXECUTE')
    OR has_function_privilege('anon',
   'public.admin_review_service_area_compliance_evidence(uuid,text,text)','EXECUTE')
    OR NOT has_function_privilege('authenticated',
   'public.admin_review_service_area_compliance_evidence(uuid,text,text)','EXECUTE') THEN
  RAISE EXCEPTION 'Compliance evidence RPC execute grants are incorrect';
 END IF;
END $privilege_tests$;

-- The migration commits its own transaction; start a fresh one so SET LOCAL
-- and the authenticated administrator claims remain active for the RPC tests.
BEGIN;

-- Storage uploads must fail closed for AAL1 admins, non-admin AAL2 users,
-- and administrators whose TIMOVO session has been revoked.
SELECT set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
SELECT set_config('timovo.session_active','true',true);
SET LOCAL ROLE authenticated;
DO $aal1_upload$ BEGIN
 BEGIN
  INSERT INTO storage.objects(bucket_id,name,owner,metadata)
  VALUES('service-area-compliance-evidence','denied/aal1.pdf','20000000-0000-4000-8000-000000000001','{"mimetype":"application/pdf"}');
  RAISE EXCEPTION 'AAL1 administrator must not upload compliance evidence';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
END $aal1_upload$;
RESET ROLE;

SELECT set_config('request.jwt.claim.sub','40000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);
SET LOCAL ROLE authenticated;
DO $nonadmin_upload$ BEGIN
 BEGIN
  INSERT INTO storage.objects(bucket_id,name,owner,metadata)
  VALUES('service-area-compliance-evidence','denied/nonadmin.pdf','40000000-0000-4000-8000-000000000001','{"mimetype":"application/pdf"}');
  RAISE EXCEPTION 'Non-administrator must not upload compliance evidence';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
END $nonadmin_upload$;
RESET ROLE;

SELECT set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','false',true);
SET LOCAL ROLE authenticated;
DO $revoked_upload$ BEGIN
 BEGIN
  INSERT INTO storage.objects(bucket_id,name,owner,metadata)
  VALUES('service-area-compliance-evidence','denied/revoked.pdf','20000000-0000-4000-8000-000000000001','{"mimetype":"application/pdf"}');
  RAISE EXCEPTION 'Revoked administrator session must not upload compliance evidence';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
END $revoked_upload$;
RESET ROLE;

SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);
SELECT set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SET LOCAL ROLE authenticated;
DO $upload$ DECLARE v_object uuid; v_result jsonb; BEGIN
 INSERT INTO storage.objects(bucket_id,name,owner,metadata)
 VALUES('service-area-compliance-evidence','ado-ekiti/car-ride/legal-authority/regulator-letter.pdf',
 '20000000-0000-4000-8000-000000000001','{"mimetype":"application/pdf"}')
 RETURNING id INTO v_object;
 v_result:=public.admin_register_service_area_compliance_evidence(
  '10000000-0000-4000-8000-000000000001','car_ride','legal_authority',
  'ado-ekiti/car-ride/legal-authority/regulator-letter.pdf',
  'Regulatory classification letter','Relevant regulator','REF-001',current_date,null
 );
 IF v_result->>'review_status'<>'pending' THEN RAISE EXCEPTION 'New evidence must begin pending'; END IF;
 IF (v_result->>'evidence_id') IS NULL THEN
  RAISE EXCEPTION 'Evidence metadata was not linked to the private storage object';
 END IF;
 INSERT INTO evidence_test_ids VALUES((v_result->>'evidence_id')::uuid);
END $upload$;
RESET ROLE;

-- The uploader cannot approve their own evidence; a second MFA administrator can.
SELECT set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
SELECT set_config('timovo.session_active','true',true);
SET LOCAL ROLE authenticated;
DO $self_review$ DECLARE v_id uuid; BEGIN
 SELECT id INTO v_id FROM evidence_test_ids;
 BEGIN
  PERFORM public.admin_review_service_area_compliance_evidence(v_id,'verified','Attempted self-review');
  RAISE EXCEPTION 'Uploader must not verify own evidence';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE 'Evidence uploader cannot verify or reject their own document%' THEN RAISE; END IF;
 END;
END $self_review$;
RESET ROLE;

SELECT set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000001',true);
SELECT set_config('timovo.session_active','true',true);
SET LOCAL ROLE authenticated;
-- Verified evidence must be attached to the matching check before approval can be saved.
DO $approval$ DECLARE v_id uuid; v_checks jsonb; v_result jsonb; BEGIN
 SELECT id INTO v_id FROM evidence_test_ids;
 PERFORM public.admin_review_service_area_compliance_evidence(v_id,'verified','Issuer and document authenticity checked');
 v_checks:=jsonb_build_object(
  'legal_authority',jsonb_build_object('status','approved','note','Written regulator classification checked','evidence_id',upper(v_id::text)),
  'local_permits',jsonb_build_object('status','pending','note','','evidence_id',null),
  'insurance_liability',jsonb_build_object('status','pending','note','','evidence_id',null),
  'driver_verification',jsonb_build_object('status','pending','note','','evidence_id',null),
  'vehicle_roadworthiness',jsonb_build_object('status','pending','note','','evidence_id',null),
  'safety_plan',jsonb_build_object('status','pending','note','','evidence_id',null),
  'emergency_response',jsonb_build_object('status','pending','note','','evidence_id',null),
  'customer_support',jsonb_build_object('status','pending','note','','evidence_id',null)
 );
 v_result:=public.admin_upsert_service_area_compliance(
  '10000000-0000-4000-8000-000000000001','car_ride',v_checks,'Evidence-backed test'
 );
 IF (v_result->>'saved')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'Verified evidence-backed approval did not save'; END IF;
END $approval$;
RESET ROLE;
DO $snapshot$ DECLARE v_result jsonb; BEGIN
 v_result:=private.timovo_service_area_compliance_snapshot('10000000-0000-4000-8000-000000000001','car_ride');
 IF (v_result->'missing_checks') ? 'legal_authority' THEN
  RAISE EXCEPTION 'Uppercase UUID must resolve to verified legal evidence';
 END IF;
 IF (v_result->>'ready')::boolean IS DISTINCT FROM false THEN
  RAISE EXCEPTION 'A city must remain not ready while seven mandatory checks are pending';
 END IF;
END $snapshot$;

-- Motorcycle parcel legal authority and local permits can never be waived.
-- Core insurance and roadworthiness controls are also non-waivable.
SET LOCAL ROLE authenticated;
DO $nonwaivable_checks$ DECLARE v_checks jsonb; BEGIN
 v_checks:=jsonb_build_object(
  'legal_authority',jsonb_build_object('status','not_required','note','Attempted exemption without regulator approval'),
  'local_permits',jsonb_build_object('status','pending','note','','evidence_id',null),
  'insurance_liability',jsonb_build_object('status','pending','note','','evidence_id',null),
  'driver_verification',jsonb_build_object('status','pending','note','','evidence_id',null),
  'vehicle_roadworthiness',jsonb_build_object('status','pending','note','','evidence_id',null),
  'safety_plan',jsonb_build_object('status','pending','note','','evidence_id',null),
  'emergency_response',jsonb_build_object('status','pending','note','','evidence_id',null),
  'customer_support',jsonb_build_object('status','pending','note','','evidence_id',null)
 );
 BEGIN
  PERFORM public.admin_upsert_service_area_compliance(
   '10000000-0000-4000-8000-000000000001','motorcycle_parcel',v_checks,'Attempt to waive motorcycle legal authority'
  );
  RAISE EXCEPTION 'Motorcycle parcel legal authority must not be waivable';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE 'This compliance category cannot be waived for this service%' THEN RAISE; END IF;
 END;
 v_checks:=jsonb_set(v_checks,'{legal_authority,status}','"pending"'::jsonb);
 v_checks:=jsonb_set(v_checks,'{insurance_liability,status}','"not_required"'::jsonb);
 v_checks:=jsonb_set(v_checks,'{insurance_liability,note}','"Attempted insurance exemption"'::jsonb);
 BEGIN
  PERFORM public.admin_upsert_service_area_compliance(
   '10000000-0000-4000-8000-000000000001','car_ride',v_checks,'Attempt to waive insurance'
  );
  RAISE EXCEPTION 'Insurance must not be waivable';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE 'This compliance category cannot be waived for this service%' THEN RAISE; END IF;
 END;
END $nonwaivable_checks$;

RESET ROLE;

-- Evidence registration must reject an invalid MIME type, a file owned by
-- another administrator, and evidence that was already expired at registration.
SELECT set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);
SET LOCAL ROLE authenticated;
DO $invalid_evidence$ DECLARE v_name text; BEGIN
 INSERT INTO storage.objects(bucket_id,name,owner,metadata)
 VALUES('service-area-compliance-evidence','test/invalid.txt','30000000-0000-4000-8000-000000000001','{"mimetype":"text/plain"}')
 RETURNING name INTO v_name;
 BEGIN
  PERFORM public.admin_register_service_area_compliance_evidence(
   '10000000-0000-4000-8000-000000000001','car_ride','local_permits',v_name,
   'Invalid file','Relevant authority',null,current_date,null
  );
  RAISE EXCEPTION 'Unsupported evidence MIME type must be rejected';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE 'Evidence must be a PDF, JPEG or PNG%' THEN RAISE; END IF;
 END;

 INSERT INTO storage.objects(bucket_id,name,owner,metadata)
 VALUES('service-area-compliance-evidence','test/wrong-owner.pdf','20000000-0000-4000-8000-000000000001','{"mimetype":"application/pdf"}')
 RETURNING name INTO v_name;
 BEGIN
  PERFORM public.admin_register_service_area_compliance_evidence(
   '10000000-0000-4000-8000-000000000001','car_ride','local_permits',v_name,
   'Wrong owner file','Relevant authority',null,current_date,null
  );
  RAISE EXCEPTION 'Evidence uploaded by another account must be rejected';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE 'Uploaded private evidence file was not found%' THEN RAISE; END IF;
 END;

 INSERT INTO storage.objects(bucket_id,name,owner,metadata)
 VALUES('service-area-compliance-evidence','test/expired.pdf','30000000-0000-4000-8000-000000000001','{"mimetype":"application/pdf"}')
 RETURNING name INTO v_name;
 BEGIN
  PERFORM public.admin_register_service_area_compliance_evidence(
   '10000000-0000-4000-8000-000000000001','car_ride','local_permits',v_name,
   'Expired permit','Relevant authority','EXPIRED-001',current_date-30,current_date-1
  );
  RAISE EXCEPTION 'Expired evidence must not be registered as current';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE 'Expired evidence cannot be registered as current evidence%' THEN RAISE; END IF;
 END;
END $invalid_evidence$;
RESET ROLE;

-- Evidence from another city or service must not be attached to a compliance
-- decision, even when it was independently verified by a different admin.
INSERT INTO public.service_cities(id,country)
VALUES('10000000-0000-4000-8000-000000000002','Nigeria');

SELECT set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);
SET LOCAL ROLE authenticated;
DO $upload_other_city$ DECLARE v_name text; v_result jsonb; BEGIN
 INSERT INTO storage.objects(bucket_id,name,owner,metadata)
 VALUES('service-area-compliance-evidence','other-city/car-ride/legal-authority/letter.pdf',
 '20000000-0000-4000-8000-000000000001','{"mimetype":"application/pdf"}')
 RETURNING name INTO v_name;
 v_result:=public.admin_register_service_area_compliance_evidence(
  '10000000-0000-4000-8000-000000000002','car_ride','legal_authority',v_name,
  'Other city authority letter','Relevant regulator','CITY-002',current_date,null
 );
 INSERT INTO evidence_test_other_city VALUES((v_result->>'evidence_id')::uuid);
END $upload_other_city$;
RESET ROLE;

SELECT set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);
SET LOCAL ROLE authenticated;
DO $wrong_city_link$ DECLARE v_id uuid; v_checks jsonb; BEGIN
 SELECT id INTO v_id FROM evidence_test_other_city;
 PERFORM public.admin_review_service_area_compliance_evidence(v_id,'verified','Second administrator checked issuing authority');
 v_checks:=jsonb_build_object(
  'legal_authority',jsonb_build_object('status','approved','note','Evidence intentionally linked to the wrong city','evidence_id',v_id),
  'local_permits',jsonb_build_object('status','pending','note','','evidence_id',null),
  'insurance_liability',jsonb_build_object('status','pending','note','','evidence_id',null),
  'driver_verification',jsonb_build_object('status','pending','note','','evidence_id',null),
  'vehicle_roadworthiness',jsonb_build_object('status','pending','note','','evidence_id',null),
  'safety_plan',jsonb_build_object('status','pending','note','','evidence_id',null),
  'emergency_response',jsonb_build_object('status','pending','note','','evidence_id',null),
  'customer_support',jsonb_build_object('status','pending','note','','evidence_id',null)
 );
 BEGIN
  PERFORM public.admin_upsert_service_area_compliance(
   '10000000-0000-4000-8000-000000000001','car_ride',v_checks,'Wrong-city evidence must fail'
  );
  RAISE EXCEPTION 'Evidence for another city must not be accepted';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE 'Evidence for legal_authority must be verified, current and linked to this city and service%' THEN RAISE; END IF;
 END;
END $wrong_city_link$;
RESET ROLE;

SELECT set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);
SET LOCAL ROLE authenticated;
DO $upload_other_service$ DECLARE v_name text; v_result jsonb; BEGIN
 INSERT INTO storage.objects(bucket_id,name,owner,metadata)
 VALUES('service-area-compliance-evidence','ado-ekiti/motorcycle-parcel/legal-authority/permit.pdf',
 '20000000-0000-4000-8000-000000000001','{"mimetype":"application/pdf"}')
 RETURNING name INTO v_name;
 v_result:=public.admin_register_service_area_compliance_evidence(
  '10000000-0000-4000-8000-000000000001','motorcycle_parcel','legal_authority',v_name,
  'Courier authority permit','Relevant regulator','PARCEL-001',current_date,null
 );
 INSERT INTO evidence_test_other_service VALUES((v_result->>'evidence_id')::uuid);
END $upload_other_service$;
RESET ROLE;

SELECT set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);
SET LOCAL ROLE authenticated;
DO $wrong_service_link$ DECLARE v_id uuid; v_checks jsonb; BEGIN
 SELECT id INTO v_id FROM evidence_test_other_service;
 PERFORM public.admin_review_service_area_compliance_evidence(v_id,'verified','Second administrator checked courier authority');
 v_checks:=jsonb_build_object(
  'legal_authority',jsonb_build_object('status','approved','note','Evidence intentionally linked to the wrong service','evidence_id',v_id),
  'local_permits',jsonb_build_object('status','pending','note','','evidence_id',null),
  'insurance_liability',jsonb_build_object('status','pending','note','','evidence_id',null),
  'driver_verification',jsonb_build_object('status','pending','note','','evidence_id',null),
  'vehicle_roadworthiness',jsonb_build_object('status','pending','note','','evidence_id',null),
  'safety_plan',jsonb_build_object('status','pending','note','','evidence_id',null),
  'emergency_response',jsonb_build_object('status','pending','note','','evidence_id',null),
  'customer_support',jsonb_build_object('status','pending','note','','evidence_id',null)
 );
 BEGIN
  PERFORM public.admin_upsert_service_area_compliance(
   '10000000-0000-4000-8000-000000000001','car_ride',v_checks,'Wrong-service evidence must fail'
  );
  RAISE EXCEPTION 'Evidence for motorcycle parcel must not be accepted for car ride';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE 'Evidence for legal_authority must be verified, current and linked to this city and service%' THEN RAISE; END IF;
 END;
END $wrong_service_link$;

RESET ROLE;

-- Verified evidence must also match the exact compliance check key.
SELECT set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);
SET LOCAL ROLE authenticated;
DO $upload_wrong_key$
DECLARE v_result jsonb; v_name text;
BEGIN
 INSERT INTO storage.objects(bucket_id,name,owner,metadata)
 VALUES('service-area-compliance-evidence','ado-ekiti/car-ride/local-permits/permit-letter.pdf',
  '20000000-0000-4000-8000-000000000001','{"mimetype":"application/pdf"}')
 RETURNING name INTO v_name;
 v_result:=public.admin_register_service_area_compliance_evidence(
  '10000000-0000-4000-8000-000000000001','car_ride','local_permits',v_name,
  'Local permit letter','Relevant local authority','PERMIT-KEY-001',current_date,null
 );
 INSERT INTO evidence_test_wrong_key VALUES((v_result->>'evidence_id')::uuid);
END $upload_wrong_key$;
RESET ROLE;

SELECT set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);
SET LOCAL ROLE authenticated;
DO $wrong_key_link$
DECLARE v_id uuid; v_checks jsonb;
BEGIN
 SELECT id INTO v_id FROM evidence_test_wrong_key;
 PERFORM public.admin_review_service_area_compliance_evidence(v_id,'verified','Issuer and permit category independently checked');
 v_checks:=jsonb_build_object(
  'legal_authority',jsonb_build_object('status','approved','note','Wrong check-key evidence must fail','evidence_id',v_id),
  'local_permits',jsonb_build_object('status','pending','note','','evidence_id',null),
  'insurance_liability',jsonb_build_object('status','pending','note','','evidence_id',null),
  'driver_verification',jsonb_build_object('status','pending','note','','evidence_id',null),
  'vehicle_roadworthiness',jsonb_build_object('status','pending','note','','evidence_id',null),
  'safety_plan',jsonb_build_object('status','pending','note','','evidence_id',null),
  'emergency_response',jsonb_build_object('status','pending','note','','evidence_id',null),
  'customer_support',jsonb_build_object('status','pending','note','','evidence_id',null)
 );
 BEGIN
  PERFORM public.admin_upsert_service_area_compliance(
   '10000000-0000-4000-8000-000000000001','car_ride',v_checks,'Wrong check-key evidence must fail'
  );
  RAISE EXCEPTION 'Evidence linked to another check key must be rejected';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE 'Evidence for legal_authority must be verified, current and linked to this city and service%' THEN RAISE; END IF;
 END;
END $wrong_key_link$;
RESET ROLE;

-- A document that expires after independent verification must stop the live
-- readiness snapshot even if the saved compliance row still says approved.
DO $post_verification_expiry$
DECLARE v_id uuid; v_snapshot jsonb;
BEGIN
 SELECT id INTO v_id FROM evidence_test_ids;
 UPDATE public.service_area_compliance_evidence
 SET valid_until=(now() at time zone 'Africa/Lagos')::date-1
 WHERE id=v_id;
 v_snapshot:=private.timovo_service_area_compliance_snapshot(
  '10000000-0000-4000-8000-000000000001','car_ride'
 );
 IF (v_snapshot->>'ready')::boolean IS DISTINCT FROM false
    OR NOT (v_snapshot->'missing_checks' ? 'legal_authority') THEN
  RAISE EXCEPTION 'Evidence expiry after verification must immediately block readiness';
 END IF;
END $post_verification_expiry$;

RESET ROLE;
ROLLBACK;
