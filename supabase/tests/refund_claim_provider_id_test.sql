\set ON_ERROR_STOP on
DO $$ BEGIN
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon NOLOGIN; END IF;
END $$;
CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$ SELECT coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,'{}'::jsonb) $$;
CREATE OR REPLACE FUNCTION private.timovo_session_is_active() RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT current_setting('request.jwt.claim.session_active',true)='true' $$;
CREATE TABLE public.admin_users(user_id uuid PRIMARY KEY);
CREATE TABLE public.bookings(id uuid PRIMARY KEY);
CREATE TABLE public.trip_payment_attempts(
 id uuid PRIMARY KEY, booking_id uuid NOT NULL, payer_id uuid NOT NULL, provider text NOT NULL,
 provider_reference text NOT NULL, amount numeric(12,2) NOT NULL, amount_refunded numeric(12,2) NOT NULL DEFAULT 0,
 currency text NOT NULL, status text NOT NULL
);
CREATE TABLE public.trip_refund_requests(
 id uuid PRIMARY KEY, booking_id uuid NOT NULL, payment_attempt_id uuid NOT NULL, passenger_id uuid NOT NULL,
 amount numeric(12,2) NOT NULL, currency text NOT NULL, passenger_reason text NOT NULL, status text NOT NULL,
 provider_refund_id text, provider_refund_reference text, provider_status text,
 updated_at timestamptz NOT NULL DEFAULT now()
);
INSERT INTO public.admin_users VALUES ('00000000-0000-0000-0000-000000000099');
INSERT INTO public.bookings VALUES
 ('00000000-0000-0000-0000-000000000081'),('00000000-0000-0000-0000-000000000082'),('00000000-0000-0000-0000-000000000083');
INSERT INTO public.trip_payment_attempts VALUES
 ('00000000-0000-0000-0000-000000000091','00000000-0000-0000-0000-000000000081','00000000-0000-0000-0000-000000000099','paystack','TIMOVO_TEST_CHARGE_91',1000,0,'NGN','succeeded'),
 ('00000000-0000-0000-0000-000000000092','00000000-0000-0000-0000-000000000082','00000000-0000-0000-0000-000000000099','paystack','TIMOVO_TEST_CHARGE_92',1000,0,'NGN','succeeded'),
 ('00000000-0000-0000-0000-000000000093','00000000-0000-0000-0000-000000000083','00000000-0000-0000-0000-000000000099','paystack','TIMOVO_TEST_CHARGE_93',1000,0,'NGN','succeeded');
INSERT INTO public.trip_refund_requests VALUES
 ('00000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000081','00000000-0000-0000-0000-000000000091','00000000-0000-0000-0000-000000000099',250,'NGN','synthetic existing provider ID','approved','paystack-refund-existing-1',NULL,NULL),
 ('00000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000082','00000000-0000-0000-0000-000000000092','00000000-0000-0000-0000-000000000099',250,'NGN','synthetic first submission','approved',NULL,NULL,NULL),
 ('00000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000083','00000000-0000-0000-0000-000000000093','00000000-0000-0000-0000-000000000099',250,'NGN','synthetic existing provider reference','approved',NULL,'TIMOVO_REFUND_00000000000000000000000000000003','pending');
\i supabase/migrations/20261230230000_fail_closed_existing_paystack_refund_identity.sql
SET ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000099',false);
SELECT set_config('request.jwt.claims','{"aal":"aal2","sub":"00000000-0000-0000-0000-000000000099"}',false);
SELECT set_config('request.jwt.claim.session_active','true',false);
DO $claims$
DECLARE v_existing jsonb; v_first jsonb; v_repeat jsonb; v_reference jsonb;
BEGIN
 v_existing := public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000001');
 IF v_existing->>'action'<>'reconcile' OR v_existing->>'request_status'<>'processing' THEN RAISE EXCEPTION 'Existing provider ID must be lookup-only: %',v_existing; END IF;
 IF v_existing->>'refund_reference'<>'TIMOVO_REFUND_00000000000000000000000000000001' THEN RAISE EXCEPTION 'Stable reference missing: %',v_existing; END IF;
 v_reference := public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000003');
 IF v_reference->>'action'<>'reconcile' THEN RAISE EXCEPTION 'Existing provider reference/status must be lookup-only: %',v_reference; END IF;
 v_first := public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000002');
 IF v_first->>'action'<>'submit' OR v_first->>'request_status'<>'processing' THEN RAISE EXCEPTION 'First clean approved refund must be claimed for submission: %',v_first; END IF;
 v_repeat := public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000002');
 IF v_repeat->>'action'<>'reconcile' OR v_repeat->>'request_status'<>'processing' OR v_repeat->>'refund_reference' IS DISTINCT FROM v_first->>'refund_reference' THEN RAISE EXCEPTION 'Repeat claim must preserve reference and remain lookup-only: first %, repeated %',v_first,v_repeat; END IF;
END $claims$;
DO $auth_guards$
BEGIN
 PERFORM set_config('request.jwt.claims','{"aal":"aal1","sub":"00000000-0000-0000-0000-000000000099"}',false);
 BEGIN PERFORM public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000001'); RAISE EXCEPTION 'Expected AAL1 refund claim to be rejected';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('request.jwt.claims','{"aal":"aal2","sub":"00000000-0000-0000-0000-000000000099"}',false);
 PERFORM set_config('request.jwt.claim.session_active','false',false);
 BEGIN PERFORM public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000001'); RAISE EXCEPTION 'Expected inactive-session refund claim to be rejected';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $auth_guards$;
RESET ROLE;
DO $$ BEGIN
 IF (SELECT provider_refund_id FROM public.trip_refund_requests WHERE id='00000000-0000-0000-0000-000000000001')<>'paystack-refund-existing-1' THEN RAISE EXCEPTION 'Existing provider refund ID was overwritten'; END IF;
END $$;
SELECT 'PASS: pre-existing provider identity never receives a second submission claim' AS test_result;
