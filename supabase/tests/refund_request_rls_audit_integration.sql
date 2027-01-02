\set ON_ERROR_STOP on
BEGIN;
CREATE EXTENSION IF NOT EXISTS pgcrypto;
DO $roles$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon NOLOGIN; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='service_role') THEN CREATE ROLE service_role NOLOGIN; END IF;
END
$roles$;
CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$
 SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$
 SELECT coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,'{}'::jsonb)
$$;
CREATE OR REPLACE FUNCTION private.timovo_session_is_active() RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT coalesce(nullif(current_setting('timovo.session_active',true),''),'false')::boolean
$$;
CREATE TABLE public.admin_users(user_id uuid PRIMARY KEY);
CREATE TABLE public.trip_payment_attempts(id uuid PRIMARY KEY,booking_id uuid,payer_id uuid,provider text,status text,amount numeric(12,2),currency text NOT NULL DEFAULT 'NGN',amount_refunded numeric(12,2) DEFAULT 0,provider_reference text,created_at timestamptz DEFAULT now());
CREATE TABLE public.bookings(id uuid PRIMARY KEY,customer_id uuid,status text);
CREATE TABLE public.trip_refund_requests(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 payment_attempt_id uuid NOT NULL REFERENCES public.trip_payment_attempts(id),
 booking_id uuid NOT NULL REFERENCES public.bookings(id),
 passenger_id uuid NOT NULL,
 amount numeric(12,2) NOT NULL,
 currency text NOT NULL DEFAULT 'NGN',
 passenger_reason text NOT NULL,
 status text NOT NULL DEFAULT 'requested',
 admin_id uuid,
 admin_note text,
 provider_refund_id text,
 provider_refund_reference text,
 provider_status text,
 decided_at timestamptz,
 processed_at timestamptz,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.trip_refund_requests ENABLE ROW LEVEL SECURITY;
GRANT USAGE ON SCHEMA public,auth,private TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid(),auth.jwt(),private.timovo_session_is_active() TO authenticated;
GRANT SELECT ON public.trip_refund_requests,public.admin_users TO authenticated;
INSERT INTO public.admin_users VALUES('dddddddd-dddd-4ddd-8ddd-dddddddddddd');
INSERT INTO public.trip_payment_attempts(id,booking_id,payer_id,provider,status,amount,amount_refunded,provider_reference) VALUES('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','11111111-1111-4111-8111-111111111111','paystack','succeeded',250,0,'TIMOVO_TEST_PAYMENT');
INSERT INTO public.bookings(id,customer_id,status) VALUES('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','11111111-1111-4111-8111-111111111111','cancelled');
\ir ../migrations/20261215101000_secure_admin_refund_submission_claim.sql
\ir ../migrations/20261229110000_secure_refund_request_reads_and_audit.sql
\ir ../migrations/20261229170000_require_active_session_for_refund_rpcs.sql
\ir ../migrations/20261229180000_serialize_refund_submission_with_payout_claim.sql
\ir ../migrations/20261231004000_require_active_sessions_for_financial_direct_reads.sql

-- Refund reads must have exactly one permissive SELECT/ALL policy, and it
-- must not be broadened to PUBLIC, anon, or an inherited role.
DO $policy_contract$
DECLARE n integer; rls_enabled boolean;
BEGIN
 SELECT c.relrowsecurity INTO rls_enabled FROM pg_class c JOIN pg_namespace ns ON ns.oid=c.relnamespace WHERE ns.nspname='public' AND c.relname='trip_refund_requests';
 IF coalesce(rls_enabled,false)=false THEN RAISE EXCEPTION 'RLS disabled on trip_refund_requests'; END IF;
 SELECT count(*) INTO n FROM pg_policies
 WHERE schemaname='public' AND tablename='trip_refund_requests'
   AND permissive='PERMISSIVE' AND cmd IN ('ALL','SELECT')
   AND EXISTS (
    SELECT 1 FROM unnest(roles) AS policy_role(role_name)
    WHERE CASE
     WHEN role_name='public' THEN true
     WHEN role_name IN ('authenticated','anon') THEN true
     ELSE pg_has_role('authenticated',role_name::text,'MEMBER')
       OR pg_has_role('anon',role_name::text,'MEMBER')
    END
   );
 IF n<>1 THEN RAISE EXCEPTION 'Unexpected permissive refund read policy count: %',n; END IF;
END
$policy_contract$;

-- Passenger request creation creates an audit event; own reads require active session.
INSERT INTO public.trip_refund_requests(id,payment_attempt_id,booking_id,passenger_id,amount,passenger_reason,status)
VALUES('cccccccc-cccc-4ccc-8ccc-cccccccccccc','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','11111111-1111-4111-8111-111111111111',250,'Synthetic test refund reason','requested');

-- Security-definer admin RPCs must enforce the active-session boundary themselves.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','dddddddd-dddd-4ddd-8ddd-dddddddddddd',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','false',true);
DO $admin_rpc_revoked$
BEGIN
 BEGIN
  PERFORM * FROM public.admin_list_trip_refund_requests(10);
  RAISE EXCEPTION 'Refund admin list RPC accepted a revoked session';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM='Refund admin list RPC accepted a revoked session' THEN RAISE; END IF;
  IF SQLERRM NOT LIKE '%session is no longer active%' THEN RAISE; END IF;
 END;
 BEGIN
  PERFORM public.admin_decide_trip_refund(
   'cccccccc-cccc-4ccc-8ccc-cccccccccccc',true,'Synthetic decision note'
  );
  RAISE EXCEPTION 'Refund decision RPC accepted a revoked session';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM='Refund decision RPC accepted a revoked session' THEN RAISE; END IF;
  IF SQLERRM NOT LIKE '%session is no longer active%' THEN RAISE; END IF;
 END;
END
$admin_rpc_revoked$;
SELECT set_config('timovo.session_active','true',true);
DO $admin_rpc_active$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.admin_list_trip_refund_requests(10);
 IF n<>1 THEN RAISE EXCEPTION 'Active MFA admin RPC should list the refund request'; END IF;
END
$admin_rpc_active$;
RESET ROLE;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
SELECT set_config('timovo.session_active','true',true);
DO $passenger$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.trip_refund_requests;
 IF n<>1 THEN RAISE EXCEPTION 'Passenger with active session should see own refund; saw %',n; END IF;
END
$passenger$;
SELECT set_config('timovo.session_active','false',true);
DO $inactive$
BEGIN
 IF EXISTS(SELECT 1 FROM public.trip_refund_requests) THEN RAISE EXCEPTION 'Inactive passenger session read refund request'; END IF;
END
$inactive$;
RESET ROLE;

-- Unrelated account cannot read; admin requires both active session and aal2.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);
DO $unrelated$
BEGIN
 IF EXISTS(SELECT 1 FROM public.trip_refund_requests) THEN RAISE EXCEPTION 'Unrelated account read refund request'; END IF;
END
$unrelated$;
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','dddddddd-dddd-4ddd-8ddd-dddddddddddd',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
SELECT set_config('timovo.session_active','true',true);
DO $admin_low$
BEGIN
 IF EXISTS(SELECT 1 FROM public.trip_refund_requests) THEN RAISE EXCEPTION 'Admin without MFA read refund request'; END IF;
END
$admin_low$;
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','false',true);
DO $revoked$
BEGIN
 IF EXISTS(SELECT 1 FROM public.trip_refund_requests) THEN RAISE EXCEPTION 'Revoked admin session read refund request'; END IF;
END
$revoked$;
SELECT set_config('timovo.session_active','true',true);
DO $admin_ok$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.trip_refund_requests;
 IF n<>1 THEN RAISE EXCEPTION 'Active MFA admin should see refund request; saw %',n; END IF;
END
$admin_ok$;
RESET ROLE;

-- A status decision is captured automatically and audit rows cannot be changed.
SELECT set_config('request.jwt.claim.sub','dddddddd-dddd-4ddd-8ddd-dddddddddddd',false);
UPDATE public.trip_refund_requests
SET status='approved',admin_id='dddddddd-dddd-4ddd-8ddd-dddddddddddd',
 admin_note='Synthetic approval audit',decided_at=now()
WHERE id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
DO $audit$
DECLARE n integer; v_type text;
BEGIN
 SELECT count(*) INTO n FROM private.trip_refund_request_audit_events;
 IF n<>2 THEN RAISE EXCEPTION 'Expected creation and decision audit events; saw %',n; END IF;
 SELECT event_type INTO v_type FROM private.trip_refund_request_audit_events
 WHERE new_status='approved';
 IF v_type<>'decision_recorded' THEN RAISE EXCEPTION 'Decision audit event type incorrect: %',v_type; END IF;
 BEGIN
  UPDATE private.trip_refund_request_audit_events SET new_status='tampered'
  WHERE new_status='approved';
  RAISE EXCEPTION 'Expected audit mutation to be blocked';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM='Expected audit mutation to be blocked' THEN RAISE; END IF;
  IF SQLERRM NOT LIKE '%append-only%' THEN RAISE; END IF;
 END;
END
$audit$;

-- The final refund-submission claim must enforce active session + MFA, lock
-- booking -> payment -> request, and return the exact provider payload.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','dddddddd-dddd-4ddd-8ddd-dddddddddddd',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','false',true);
DO $claim_revoked$
BEGIN
 BEGIN
  PERFORM public.admin_claim_trip_refund_submission('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
  RAISE EXCEPTION 'Refund submission accepted a revoked session';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM='Refund submission accepted a revoked session' THEN RAISE; END IF;
  IF SQLERRM NOT LIKE '%session is no longer active%' THEN RAISE; END IF;
 END;
END
$claim_revoked$;
SELECT set_config('timovo.session_active','true',true);
DO $claim_ok$
DECLARE v jsonb;
BEGIN
 v:=public.admin_claim_trip_refund_submission('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
 IF v->>'action'<>'submit'
   OR v->>'request_status'<>'approved'
   OR v->>'payment_reference'<>'TIMOVO_TEST_PAYMENT'
   OR (v->>'amount_kobo')::bigint<>25000
   OR v->>'currency'<>'NGN' THEN
  RAISE EXCEPTION 'Approved refund returned an invalid submit contract: %',v;
 END IF;
 IF (SELECT status FROM public.trip_refund_requests WHERE id='cccccccc-cccc-4ccc-8ccc-cccccccccccc')<>'processing' THEN
  RAISE EXCEPTION 'Approved refund was not atomically moved to processing';
 END IF;
 v:=public.admin_claim_trip_refund_submission('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
 IF v->>'action'<>'reconcile' OR v->>'request_status'<>'processing' THEN
  RAISE EXCEPTION 'Processing refund did not return a lookup-only reconciliation contract: %',v;
 END IF;
END
$claim_ok$;
RESET ROLE;
UPDATE public.trip_refund_requests SET status='pending'
WHERE id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
SET LOCAL ROLE authenticated;
DO $claim_pending$
DECLARE v jsonb;
BEGIN
 v:=public.admin_claim_trip_refund_submission('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
 IF v->>'action'<>'reconcile' OR v->>'request_status'<>'pending' THEN
  RAISE EXCEPTION 'Pending refund did not return a lookup-only reconciliation contract: %',v;
 END IF;
END
$claim_pending$;
RESET ROLE;
UPDATE public.trip_payment_attempts SET status='refunded',amount_refunded=250
WHERE id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
UPDATE public.trip_refund_requests SET status='processed'
WHERE id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
SET LOCAL ROLE authenticated;
DO $claim_processed$
DECLARE v jsonb;
BEGIN
 v:=public.admin_claim_trip_refund_submission('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
 IF v->>'action'<>'reconcile' OR v->>'request_status'<>'processed' THEN
  RAISE EXCEPTION 'Processed refund with fully-refunded payment did not remain lookup-only: %',v;
 END IF;
END
$claim_processed$;
RESET ROLE;
ROLLBACK;
