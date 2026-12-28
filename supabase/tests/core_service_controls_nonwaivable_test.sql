\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN CREATE ROLE authenticated; EXCEPTION WHEN duplicate_object THEN NULL; END $$;
CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$
 SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$
 SELECT coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb
$$;
GRANT USAGE ON SCHEMA auth,private TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid(),auth.jwt() TO authenticated;
CREATE OR REPLACE FUNCTION private.timovo_session_is_active() RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT true $$;
CREATE TABLE public.admin_users(user_id uuid primary key);
CREATE TABLE public.service_cities(id uuid primary key,country text not null);
CREATE TABLE public.service_area_compliance(
 id uuid primary key default gen_random_uuid(),
 service_city_id uuid not null references public.service_cities(id),
 service_mode text not null,
 checks jsonb not null,
 notes text not null default '',
 updated_by uuid,
 updated_at timestamptz not null default now(),
 unique(service_city_id,service_mode)
);
CREATE TABLE public.service_area_compliance_audit(
 id uuid primary key default gen_random_uuid(),
 service_city_id uuid not null references public.service_cities(id),
 service_mode text not null,
 checks jsonb not null,
 notes text not null,
 changed_by uuid not null,
 changed_at timestamptz not null default now()
);
INSERT INTO public.service_cities VALUES('10000000-0000-4000-8000-000000000001','Nigeria');
INSERT INTO public.admin_users VALUES('20000000-0000-4000-8000-000000000001');
\ir ../migrations/20261228200000_require_core_service_controls_approval.sql
GRANT EXECUTE ON FUNCTION private.timovo_service_area_compliance_snapshot(uuid,text) TO authenticated;
SELECT set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SET LOCAL ROLE authenticated;
DO $test$
DECLARE v_checks jsonb; v_result jsonb;
BEGIN
 v_checks:=jsonb_build_object(
  'legal_authority',jsonb_build_object('status','not_required','note','Regulator confirms no separate authority'),
  'local_permits',jsonb_build_object('status','not_required','note','Local authority confirms no permit applies'),
  'insurance_liability',jsonb_build_object('status','approved','note','Verified active liability cover'),
  'driver_verification',jsonb_build_object('status','approved','note','Verified driver checks complete'),
  'vehicle_roadworthiness',jsonb_build_object('status','approved','note','Current roadworthiness evidence'),
  'safety_plan',jsonb_build_object('status','approved','note','Approved operational safety plan'),
  'emergency_response',jsonb_build_object('status','approved','note','Documented emergency response process'),
  'customer_support',jsonb_build_object('status','approved','note','Confirmed customer support coverage')
 );
 v_result:=public.admin_upsert_service_area_compliance(
  '10000000-0000-4000-8000-000000000001','car_ride',v_checks,'Controlled integration fixture'
 );
 IF (v_result->>'saved')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'Valid evidence set did not save'; END IF;
 IF (private.timovo_service_area_compliance_snapshot('10000000-0000-4000-8000-000000000001','car_ride')->>'ready')::boolean IS DISTINCT FROM true THEN
  RAISE EXCEPTION 'Approved core controls and justified non-applicable legal checks should pass';
 END IF;
 v_checks:=jsonb_set(v_checks,'{insurance_liability,status}','"not_required"'::jsonb);
 BEGIN
  PERFORM public.admin_upsert_service_area_compliance(
   '10000000-0000-4000-8000-000000000001','car_ride',v_checks,'Attempt to waive insurance'
  );
  RAISE EXCEPTION 'Insurance must not be waivable';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE 'Core safety and operating control insurance_liability cannot be marked not required%' THEN RAISE; END IF;
 END;
 UPDATE public.service_area_compliance SET checks=jsonb_set(checks,'{insurance_liability,status}','"not_required"'::jsonb)
 WHERE service_city_id='10000000-0000-4000-8000-000000000001' AND service_mode='car_ride';
 v_result:=private.timovo_service_area_compliance_snapshot('10000000-0000-4000-8000-000000000001','car_ride');
 IF (v_result->>'ready')::boolean IS DISTINCT FROM false OR NOT (v_result->'missing_checks' ? 'insurance_liability') THEN
  RAISE EXCEPTION 'Snapshot must reject legacy or directly inserted waived core controls';
 END IF;
END
$test$;
ROLLBACK;
