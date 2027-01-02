-- Exercise the real trip-earnings Paystack transfer recorder against a disposable schema.
-- Covers generated driver_net, duplicate success/reversal events and stale events after reversal.
\set ON_ERROR_STOP on
BEGIN;
DO $roles$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon NOLOGIN; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='service_role') THEN CREATE ROLE service_role NOLOGIN BYPASSRLS; END IF;
 -- Supabase reserves service_role; verify its existing bypass flag without mutating the role.
 IF NOT (SELECT rolbypassrls FROM pg_roles WHERE rolname='service_role') THEN
  RAISE EXCEPTION 'Disposable service_role fixture must match production BYPASSRLS behavior';
 END IF;
END
$roles$;

-- Match Supabase's trusted service_role execution boundary: it can bypass RLS,
-- while anon/authenticated cannot. This probe is disposable and rolled back.
CREATE TABLE public.timovo_service_role_rls_probe(id integer PRIMARY KEY);
INSERT INTO public.timovo_service_role_rls_probe VALUES(1);
ALTER TABLE public.timovo_service_role_rls_probe ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON public.timovo_service_role_rls_probe TO service_role;
SET LOCAL ROLE service_role;
DO $service_role_bypass$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.timovo_service_role_rls_probe;
 IF n<>1 THEN RAISE EXCEPTION 'service_role must retain its production-equivalent BYPASSRLS behavior'; END IF;
END
$service_role_bypass$;
RESET ROLE;
CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE OR REPLACE FUNCTION auth.role() RETURNS text
LANGUAGE sql STABLE AS $auth_role$
 SELECT coalesce(current_setting('request.jwt.claim.role',true),'')
$auth_role$;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid
LANGUAGE sql STABLE AS $auth_uid$
 SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$auth_uid$;
CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb
LANGUAGE sql STABLE AS $auth_jwt$
 SELECT coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb
$auth_jwt$;
CREATE OR REPLACE FUNCTION private.timovo_session_is_active() RETURNS boolean
LANGUAGE sql STABLE AS $active_session$ SELECT coalesce(nullif(current_setting('timovo.session_active',true),''),'false')::boolean $active_session$;
CREATE TABLE public.admin_users(user_id uuid PRIMARY KEY);

CREATE TABLE public.driver_payout_transfers(
 id uuid PRIMARY KEY,
 reference text NOT NULL UNIQUE,
 purpose text NOT NULL,
 compensation_id uuid,
 booking_id uuid,
 driver_id uuid NOT NULL,
 amount_kobo bigint NOT NULL,
 currency text NOT NULL DEFAULT 'NGN',
 provider text,
 prepared_by uuid,
 status text NOT NULL,
 provider_transfer_code text,
 failure_reason text,
 initiated_at timestamptz,
 prepared_at timestamptz NOT NULL DEFAULT now(),
 verified_at timestamptz,
 updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE private.fairfare_quotes(
 id uuid PRIMARY KEY,booking_id uuid,driver_id uuid,vehicle_id uuid,
 consumed_offer_id uuid,consumed_at timestamptz,currency text,
 commission_rate numeric(7,6),required_driver_net numeric(12,2),created_at timestamptz DEFAULT now()
);
CREATE TABLE public.driver_offers(
 id uuid PRIMARY KEY,booking_id uuid,driver_id uuid,vehicle_id uuid,status text,
 offered_fare numeric(12,2),passenger_counter_fare numeric(12,2),
 driver_counter_fare numeric(12,2),created_at timestamptz DEFAULT now()
);
CREATE TABLE public.trip_refund_requests(
 id uuid PRIMARY KEY,
 payment_attempt_id uuid NOT NULL,
 booking_id uuid NOT NULL,
 passenger_id uuid NOT NULL,
 amount numeric(12,2) NOT NULL,
 currency text NOT NULL,
 status text NOT NULL
);
CREATE TABLE public.driver_payout_recipients(
 driver_id uuid PRIMARY KEY,provider text,currency text,status text,recipient_code text
);
CREATE TABLE public.drivers(id uuid PRIMARY KEY);
CREATE TABLE public.bookings(
 id uuid PRIMARY KEY,
 status text NOT NULL,
 driver_id uuid NOT NULL,
 agreed_fare numeric(12,2) NOT NULL,
 customer_id uuid NOT NULL,
 vehicle_id uuid,
 trip_completed_at timestamptz,
 pickup text,
 destination text,
 currency text NOT NULL DEFAULT 'NGN',
 service_type text NOT NULL DEFAULT 'Ride',
 city text NOT NULL DEFAULT 'Ado-Ekiti'
);
CREATE TABLE public.trip_payment_attempts(
 id uuid PRIMARY KEY,
 booking_id uuid NOT NULL,
 payer_id uuid NOT NULL,
 provider text NOT NULL,
 currency text NOT NULL,
 status text NOT NULL,
 amount numeric(12,2) NOT NULL,
 amount_refunded numeric(12,2) NOT NULL DEFAULT 0,
 paid_at timestamptz,
 provider_reference text
);
CREATE TABLE public.driver_payout_ledger(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 booking_id uuid NOT NULL UNIQUE,
 driver_id uuid NOT NULL,
 currency text NOT NULL DEFAULT 'NGN',
 gross_fare numeric(14,2) NOT NULL,
 platform_fee numeric(14,2) NOT NULL,
 driver_net numeric(14,2) GENERATED ALWAYS AS (gross_fare-platform_fee) STORED,
 provider text NOT NULL,
 provider_reference text NOT NULL UNIQUE,
 provider_status text NOT NULL,
 verified_at timestamptz NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.driver_cancellation_compensations(
 id uuid PRIMARY KEY,
 decision_status text,
 provider text,
 provider_reference text,
 provider_status text,
 paid_at timestamptz
);
CREATE OR REPLACE FUNCTION public.record_verified_driver_cancellation_compensation(
 uuid,text,text,text,timestamptz
) RETURNS void LANGUAGE plpgsql AS $stub$ BEGIN RETURN; END; $stub$;

\ir ../migrations/20261223061000_secure_trip_earnings_payout_preparation.sql
\ir ../migrations/20261223062000_reconcile_trip_earnings_payouts.sql
\ir ../migrations/20261223064000_admin_trip_earnings_payout_candidates.sql
\ir ../migrations/20261223065000_idempotent_trip_earnings_transfer_webhooks.sql
\ir ../migrations/20261229120000_guard_payout_transfer_status_transitions.sql
\ir ../migrations/20261223091000_driver_earnings_statement_read_model.sql

\ir ../migrations/20261229140000_require_complete_trip_payout_snapshots.sql
\ir ../migrations/20261229130000_snapshot_payout_recipient_for_transfer_reconciliation.sql
\ir ../migrations/20261229160000_revalidate_payout_before_transfer_claim.sql
\ir ../migrations/20261231260000_reconcile_driver_set_fare_payouts.sql

DO $provider_event_acl$
DECLARE v_function regprocedure := 'public.record_paystack_driver_transfer_event(text,text,text,timestamp with time zone,text)'::regprocedure;
BEGIN
 IF has_function_privilege('anon',v_function,'EXECUTE') THEN
  RAISE EXCEPTION 'anon unexpectedly has provider-event execution privilege';
 END IF;
 IF has_function_privilege('authenticated',v_function,'EXECUTE') THEN
  RAISE EXCEPTION 'authenticated unexpectedly has provider-event execution privilege';
 END IF;
 IF NOT has_function_privilege('service_role',v_function,'EXECUTE') THEN
  RAISE EXCEPTION 'service_role is missing provider-event execution privilege';
 END IF;
END
$provider_event_acl$;

INSERT INTO public.drivers(id) VALUES
 ('20000000-0000-4000-8000-000000000002');
INSERT INTO public.bookings(id,status,driver_id,agreed_fare,customer_id,vehicle_id,trip_completed_at,currency) VALUES
 ('20000000-0000-4000-8000-000000000001','completed',
  '20000000-0000-4000-8000-000000000002',100.00,
  '20000000-0000-4000-8000-000000000003',
  '20000000-0000-4000-8000-000000000007',now(),'NGN');
INSERT INTO public.trip_payment_attempts(
 id,booking_id,payer_id,provider,currency,status,amount,amount_refunded,paid_at,provider_reference
) VALUES (
 '20000000-0000-4000-8000-000000000004',
 '20000000-0000-4000-8000-000000000001',
 '20000000-0000-4000-8000-000000000003',
 'paystack','NGN','succeeded',100.00,0,now(),'charge_ref_200000000001'
);
INSERT INTO private.fairfare_quotes(
 id,booking_id,driver_id,vehicle_id,consumed_offer_id,consumed_at,currency,commission_rate,required_driver_net
) VALUES (
 '20000000-0000-4000-8000-000000000006',
 '20000000-0000-4000-8000-000000000001',
 '20000000-0000-4000-8000-000000000002',
 '20000000-0000-4000-8000-000000000007',
 '20000000-0000-4000-8000-00000000000a',now(),'NGN',0.20,75.00
);
INSERT INTO public.driver_offers(
 id,booking_id,driver_id,vehicle_id,status,offered_fare
) VALUES (
 '20000000-0000-4000-8000-00000000000a',
 '20000000-0000-4000-8000-000000000001',
 '20000000-0000-4000-8000-000000000002',
 '20000000-0000-4000-8000-000000000007','accepted',100.00
);
INSERT INTO public.driver_payout_recipients(driver_id,provider,currency,status,recipient_code)
VALUES('20000000-0000-4000-8000-000000000002','paystack','NGN','active','RCP_TEST0001');
INSERT INTO public.admin_users(user_id)
VALUES('20000000-0000-4000-8000-00000000000b');

INSERT INTO public.driver_payout_transfers(
 id,reference,purpose,booking_id,driver_id,payment_attempt_id,fare_quote_id,
 gross_fare,platform_fee,driver_net,commission_rate,amount_kobo,status,provider
) VALUES (
 '20000000-0000-4000-8000-000000000005','tmv_trip_earnings_200000000001',
 'trip_earnings','20000000-0000-4000-8000-000000000001',
 '20000000-0000-4000-8000-000000000002',
 '20000000-0000-4000-8000-000000000004',
 '20000000-0000-4000-8000-000000000006',
 100.00,20.00,80.00,0.20,8000,'prepared','paystack'
);

SELECT set_config('request.jwt.claim.sub','20000000-0000-4000-8000-00000000000b',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);

-- Candidate-list read model must use the same driver-submitted fare and
-- one-successful-charge rules as payout preparation and transfer claim.
INSERT INTO public.bookings(
 id,status,driver_id,agreed_fare,customer_id,vehicle_id,trip_completed_at,currency,pickup,destination
) VALUES (
 '20000000-0000-4000-8000-000000000012','completed',
 '20000000-0000-4000-8000-000000000002',100.00,
 '20000000-0000-4000-8000-000000000003',
 '20000000-0000-4000-8000-000000000007',now(),'NGN','Ado-Ekiti','Ikere-Ekiti'
);
INSERT INTO public.trip_payment_attempts(
 id,booking_id,payer_id,provider,currency,status,amount,amount_refunded,paid_at,provider_reference
) VALUES (
 '20000000-0000-4000-8000-000000000013',
 '20000000-0000-4000-8000-000000000012',
 '20000000-0000-4000-8000-000000000003',
 'paystack','NGN','succeeded',100.00,0,now(),'candidate_charge_0012'
);
INSERT INTO public.driver_offers(id,booking_id,driver_id,vehicle_id,status,offered_fare)
VALUES(
 '20000000-0000-4000-8000-000000000014',
 '20000000-0000-4000-8000-000000000012',
 '20000000-0000-4000-8000-000000000002',
 '20000000-0000-4000-8000-000000000007','accepted',100.00
);
INSERT INTO private.fairfare_quotes(
 id,booking_id,driver_id,vehicle_id,consumed_offer_id,consumed_at,currency,commission_rate,required_driver_net
) VALUES (
 '20000000-0000-4000-8000-000000000015',
 '20000000-0000-4000-8000-000000000012',
 '20000000-0000-4000-8000-000000000002',
 '20000000-0000-4000-8000-000000000007',
 '20000000-0000-4000-8000-000000000014',now(),'NGN',0.25,75.00
);
DO $candidate_single_charge$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.admin_list_trip_earnings_payout_candidates(50)
 WHERE booking_id='20000000-0000-4000-8000-000000000012';
 IF n<>1 THEN RAISE EXCEPTION 'A valid driver-set fare with one successful payment was not listed'; END IF;
END
$candidate_single_charge$;
INSERT INTO public.trip_payment_attempts(
 id,booking_id,payer_id,provider,currency,status,amount,amount_refunded,paid_at,provider_reference
) VALUES (
 '20000000-0000-4000-8000-000000000016',
 '20000000-0000-4000-8000-000000000012',
 '20000000-0000-4000-8000-000000000003',
 'paystack','NGN','succeeded',100.00,0,now(),'candidate_duplicate_charge_0012'
);
DO $candidate_duplicate_charge$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.admin_list_trip_earnings_payout_candidates(50)
 WHERE booking_id='20000000-0000-4000-8000-000000000012';
 IF n<>0 THEN RAISE EXCEPTION 'Candidate list included a booking with duplicate successful charges'; END IF;
END
$candidate_duplicate_charge$;
UPDATE public.trip_payment_attempts
SET amount_refunded=1
WHERE id='20000000-0000-4000-8000-000000000013';
DO $candidate_refunded_plus_valid_charge$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.admin_list_trip_earnings_payout_candidates(50)
 WHERE booking_id='20000000-0000-4000-8000-000000000012';
 IF n<>0 THEN RAISE EXCEPTION 'Candidate list included a refunded success plus a second successful charge'; END IF;
END
$candidate_refunded_plus_valid_charge$;
DELETE FROM public.trip_payment_attempts
WHERE id='20000000-0000-4000-8000-000000000016';
UPDATE public.trip_payment_attempts
SET amount_refunded=0
WHERE id='20000000-0000-4000-8000-000000000013';
UPDATE private.fairfare_quotes
SET commission_rate=0.250001
WHERE id='20000000-0000-4000-8000-000000000015';
DO $candidate_commission_bound$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.admin_list_trip_earnings_payout_candidates(50)
 WHERE booking_id='20000000-0000-4000-8000-000000000012';
 IF n<>0 THEN RAISE EXCEPTION 'Candidate list accepted commission above 25 percent'; END IF;
END
$candidate_commission_bound$;
UPDATE private.fairfare_quotes
SET commission_rate=0.25
WHERE id='20000000-0000-4000-8000-000000000015';

-- Preparation must not treat a passenger counteroffer as the driver submitted fare.
INSERT INTO public.bookings(id,status,driver_id,agreed_fare,customer_id,vehicle_id,trip_completed_at,currency)
VALUES(
 '20000000-0000-4000-8000-00000000000e','completed',
 '20000000-0000-4000-8000-000000000002',100.00,
 '20000000-0000-4000-8000-000000000003',
 '20000000-0000-4000-8000-000000000007',now(),'NGN'
);
INSERT INTO public.trip_payment_attempts(
 id,booking_id,payer_id,provider,currency,status,amount,amount_refunded,paid_at,provider_reference
) VALUES (
 '20000000-0000-4000-8000-00000000000f',
 '20000000-0000-4000-8000-00000000000e',
 '20000000-0000-4000-8000-000000000003',
 'paystack','NGN','succeeded',100.00,0,now(),'charge_ref_counterfare_test'
);
INSERT INTO public.driver_offers(
 id,booking_id,driver_id,vehicle_id,status,offered_fare,passenger_counter_fare
) VALUES (
 '20000000-0000-4000-8000-000000000011',
 '20000000-0000-4000-8000-00000000000e',
 '20000000-0000-4000-8000-000000000002',
 '20000000-0000-4000-8000-000000000007','accepted',95.00,100.00
);
INSERT INTO private.fairfare_quotes(
 id,booking_id,driver_id,vehicle_id,consumed_offer_id,consumed_at,currency,commission_rate,required_driver_net
) VALUES (
 '20000000-0000-4000-8000-000000000010',
 '20000000-0000-4000-8000-00000000000e',
 '20000000-0000-4000-8000-000000000002',
 '20000000-0000-4000-8000-000000000007',
 '20000000-0000-4000-8000-000000000011',now(),'NGN',0.20,75.00
);
DO $candidate_reject_counterfare$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.admin_list_trip_earnings_payout_candidates(50)
 WHERE booking_id='20000000-0000-4000-8000-00000000000e';
 IF n<>0 THEN
  RAISE EXCEPTION 'Candidate list exposed a passenger counteroffer as a driver-set payout';
 END IF;
END
$candidate_reject_counterfare$;
DO $reject_counterfare_preparation$
DECLARE rejected boolean:=false;
BEGIN
 BEGIN
  PERFORM public.admin_prepare_trip_earnings_payout('20000000-0000-4000-8000-00000000000e');
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM<>'No accepted driver offer matches the completed trip and agreed fare' THEN RAISE; END IF;
  rejected:=true;
 END;
 IF NOT rejected OR EXISTS(SELECT 1 FROM public.driver_payout_transfers
  WHERE booking_id='20000000-0000-4000-8000-00000000000e' AND purpose='trip_earnings') THEN
  RAISE EXCEPTION 'Payout preparation accepted a passenger counteroffer instead of the driver submitted fare';
 END IF;
END;
$reject_counterfare_preparation$;

INSERT INTO public.trip_refund_requests(id,payment_attempt_id,booking_id,passenger_id,amount,currency,status)
VALUES(
 '20000000-0000-4000-8000-00000000000c',
 '20000000-0000-4000-8000-000000000004',
 '20000000-0000-4000-8000-000000000001',
 '20000000-0000-4000-8000-000000000003',
 100,'NGN','processing'
);
DO $claim_reject_open_refund$
BEGIN
 BEGIN
  PERFORM * FROM public.admin_claim_driver_payout_transfer(
   '20000000-0000-4000-8000-000000000005'
  );
  RAISE EXCEPTION 'Payout claim accepted while passenger refund was processing';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM='Payout claim accepted while passenger refund was processing' THEN RAISE; END IF;
 END;
 IF NOT EXISTS(SELECT 1 FROM public.driver_payout_transfers
  WHERE id='20000000-0000-4000-8000-000000000005' AND status='prepared') THEN
  RAISE EXCEPTION 'Refund-blocked payout claim changed transfer state';
 END IF;
END
$claim_reject_open_refund$;
DO $refund_states$
DECLARE s text;
BEGIN
 FOR s IN SELECT unnest(ARRAY['requested','approved','pending','needs_attention','processed']) LOOP
  UPDATE public.trip_refund_requests SET status=s
  WHERE id='20000000-0000-4000-8000-00000000000c';
  BEGIN
   PERFORM * FROM public.admin_claim_driver_payout_transfer(
    '20000000-0000-4000-8000-000000000005');
   RAISE EXCEPTION 'Payout claim accepted blocked refund state %',s;
  EXCEPTION WHEN OTHERS THEN
   IF SQLERRM LIKE 'Payout claim accepted blocked refund state%' THEN RAISE; END IF;
  END;
  IF NOT EXISTS(SELECT 1 FROM public.driver_payout_transfers
   WHERE id='20000000-0000-4000-8000-000000000005' AND status='prepared') THEN
   RAISE EXCEPTION 'Blocked refund state % changed transfer state',s;
  END IF;
 END LOOP;
END
$refund_states$;
DELETE FROM public.trip_refund_requests
WHERE id='20000000-0000-4000-8000-00000000000c';
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
DO $claim_reject_no_mfa$
BEGIN
 BEGIN
  PERFORM * FROM public.admin_claim_driver_payout_transfer(
   '20000000-0000-4000-8000-000000000005'
  );
  RAISE EXCEPTION 'Payout claim accepted administrator without MFA';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM='Payout claim accepted administrator without MFA' THEN RAISE; END IF;
 END;
END
$claim_reject_no_mfa$;
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','false',true);
DO $claim_reject_revoked_session$
BEGIN
 BEGIN
  PERFORM * FROM public.admin_claim_driver_payout_transfer(
   '20000000-0000-4000-8000-000000000005'
  );
  RAISE EXCEPTION 'Payout claim accepted administrator with revoked session';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM='Payout claim accepted administrator with revoked session' THEN RAISE; END IF;
 END;
END
$claim_reject_revoked_session$;
SELECT set_config('timovo.session_active','true',true);
UPDATE public.trip_payment_attempts SET amount_refunded=1
WHERE id='20000000-0000-4000-8000-000000000004';
DO $claim_reject_refund$
BEGIN
 BEGIN
  PERFORM * FROM public.admin_claim_driver_payout_transfer(
   '20000000-0000-4000-8000-000000000005'
  );
  RAISE EXCEPTION 'Payout claim accepted a refunded passenger payment';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM='Payout claim accepted a refunded passenger payment' THEN RAISE; END IF;
 END;
 IF NOT EXISTS(SELECT 1 FROM public.driver_payout_transfers
  WHERE id='20000000-0000-4000-8000-000000000005' AND status='prepared') THEN
  RAISE EXCEPTION 'Rejected payout claim changed transfer state';
 END IF;
END
$claim_reject_refund$;
UPDATE public.trip_payment_attempts SET amount_refunded=0
WHERE id='20000000-0000-4000-8000-000000000004';
-- Duplicate successful charges and partial refunds must not authorize a payout.
INSERT INTO public.trip_payment_attempts(id,booking_id,payer_id,provider,currency,status,amount,amount_refunded,paid_at,provider_reference)
VALUES ('20000000-0000-4000-8000-00000000000d','20000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000003','paystack','NGN','succeeded',100,0,now(),'duplicate_charge_test');
DO $duplicate_charge$
DECLARE rejected boolean:=false;
BEGIN
 BEGIN
  PERFORM * FROM public.admin_claim_driver_payout_transfer('20000000-0000-4000-8000-000000000005');
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM<>'Exactly one successful Paystack passenger payment is required at transfer claim' THEN RAISE; END IF;
  rejected:=true;
 END;
 IF NOT rejected OR (SELECT status FROM public.driver_payout_transfers WHERE id='20000000-0000-4000-8000-000000000005') IS DISTINCT FROM 'prepared' THEN
  RAISE EXCEPTION 'Duplicate passenger charge was not safely rejected';
 END IF;
END
$duplicate_charge$;
DELETE FROM public.trip_payment_attempts WHERE id='20000000-0000-4000-8000-00000000000d';
UPDATE public.trip_payment_attempts SET status='partially_refunded',amount_refunded=1 WHERE id='20000000-0000-4000-8000-000000000004';
DO $partial_refund$
DECLARE rejected boolean:=false;
BEGIN
 BEGIN
  PERFORM * FROM public.admin_claim_driver_payout_transfer('20000000-0000-4000-8000-000000000005');
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM<>'Exactly one successful Paystack passenger payment is required at transfer claim' THEN RAISE; END IF;
  rejected:=true;
 END;
 IF NOT rejected OR (SELECT status FROM public.driver_payout_transfers WHERE id='20000000-0000-4000-8000-000000000005') IS DISTINCT FROM 'prepared' THEN
  RAISE EXCEPTION 'Partial refund was not safely rejected';
 END IF;
END
$partial_refund$;
UPDATE public.trip_payment_attempts SET status='succeeded',amount_refunded=0 WHERE id='20000000-0000-4000-8000-000000000004';

-- Legacy counteroffer columns must never substitute for the driver's submitted fare.
UPDATE public.driver_offers
SET offered_fare=95,passenger_counter_fare=100,driver_counter_fare=NULL
WHERE id='20000000-0000-4000-8000-00000000000a';
DO $reject_passenger_counterfare$
DECLARE rejected boolean:=false;
BEGIN
 BEGIN
  PERFORM * FROM public.admin_claim_driver_payout_transfer('20000000-0000-4000-8000-000000000005');
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM<>'Accepted driver offer no longer matches the completed trip' THEN RAISE; END IF;
  rejected:=true;
 END;
 IF NOT rejected OR (SELECT status FROM public.driver_payout_transfers WHERE id='20000000-0000-4000-8000-000000000005') IS DISTINCT FROM 'prepared' THEN
  RAISE EXCEPTION 'Payout claim accepted a passenger counteroffer instead of the driver fare';
 END IF;
END;
$reject_passenger_counterfare$;
UPDATE public.driver_offers
SET passenger_counter_fare=NULL,driver_counter_fare=100
WHERE id='20000000-0000-4000-8000-00000000000a';
DO $reject_driver_counterfare$
DECLARE rejected boolean:=false;
BEGIN
 BEGIN
  PERFORM * FROM public.admin_claim_driver_payout_transfer('20000000-0000-4000-8000-000000000005');
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM<>'Accepted driver offer no longer matches the completed trip' THEN RAISE; END IF;
  rejected:=true;
 END;
 IF NOT rejected OR (SELECT status FROM public.driver_payout_transfers WHERE id='20000000-0000-4000-8000-000000000005') IS DISTINCT FROM 'prepared' THEN
  RAISE EXCEPTION 'Payout claim accepted a driver counteroffer instead of the driver submitted fare';
 END IF;
END;
$reject_driver_counterfare$;
UPDATE public.driver_offers
SET offered_fare=100,driver_counter_fare=NULL
WHERE id='20000000-0000-4000-8000-00000000000a';

DO $claim$
DECLARE v record;
BEGIN
 SELECT * INTO v FROM public.admin_claim_driver_payout_transfer(
  '20000000-0000-4000-8000-000000000005'
 );
 IF v.transfer_reference<>'tmv_trip_earnings_200000000001'
    OR v.amount_kobo<>8000
    OR v.purpose<>'trip_earnings' THEN
  RAISE EXCEPTION 'Atomic payout claim returned an unexpected snapshot';
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_payout_transfers
  WHERE id='20000000-0000-4000-8000-000000000005'
    AND status='initiating'
    AND recipient_code_snapshot IS NOT NULL) THEN
  RAISE EXCEPTION 'Payout claim did not atomically snapshot recipient and mark initiating';
 END IF;
END
$claim$;
-- Even callers presenting an authenticated or anonymous JWT claim must be rejected.
SELECT set_config('request.jwt.claim.role','authenticated',true);
DO $provider_event_reject_authenticated$
BEGIN
 BEGIN
  PERFORM public.record_paystack_driver_transfer_event(
   'tmv_trip_earnings_200000000001','pending','trf_untrusted_authenticated',null,null
  );
  RAISE EXCEPTION 'Authenticated caller invoked the privileged Paystack recorder';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
 IF (SELECT status FROM public.driver_payout_transfers
     WHERE reference='tmv_trip_earnings_200000000001') IS DISTINCT FROM 'initiating' THEN
  RAISE EXCEPTION 'Rejected authenticated provider event mutated the payout';
 END IF;
END
$provider_event_reject_authenticated$;
SELECT set_config('request.jwt.claim.role','anon',true);
DO $provider_event_reject_anon$
BEGIN
 BEGIN
  PERFORM public.record_paystack_driver_transfer_event(
   'tmv_trip_earnings_200000000001','pending','trf_untrusted_anon',null,null
  );
  RAISE EXCEPTION 'Anonymous caller invoked the privileged Paystack recorder';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
 IF (SELECT status FROM public.driver_payout_transfers
     WHERE reference='tmv_trip_earnings_200000000001') IS DISTINCT FROM 'initiating' THEN
  RAISE EXCEPTION 'Rejected anonymous provider event mutated the payout';
 END IF;
END
$provider_event_reject_anon$;
SELECT set_config('request.jwt.claim.role','service_role',true);
SELECT public.record_paystack_driver_transfer_event(
 'tmv_trip_earnings_200000000001','success','trf_200000000001',now(),null
);

DO $success$
DECLARE v_count integer; v_net numeric; v_status text;
BEGIN
 SELECT count(*),max(driver_net) INTO v_count,v_net
 FROM public.driver_payout_ledger
 WHERE booking_id='20000000-0000-4000-8000-000000000001'
   AND provider_reference='tmv_trip_earnings_200000000001'
   AND provider_status='success';
 IF v_count<>1 OR v_net<>80.00 THEN
  RAISE EXCEPTION 'Successful payout ledger row or generated net amount is incorrect';
 END IF;
 SELECT status INTO v_status FROM public.driver_payout_transfers
 WHERE reference='tmv_trip_earnings_200000000001';
 IF v_status<>'success' THEN RAISE EXCEPTION 'Transfer did not reach success'; END IF;
END
$success$;

INSERT INTO private.fairfare_quotes(id) VALUES
 ('20000000-0000-4000-8000-000000000008'),
 ('20000000-0000-4000-8000-000000000009');
INSERT INTO public.trip_payment_attempts(
 id,booking_id,payer_id,provider,currency,status,amount,amount_refunded,paid_at,provider_reference
) VALUES
 ('20000000-0000-4000-8000-000000000008','20000000-0000-4000-8000-000000000008',
  '20000000-0000-4000-8000-000000000003','paystack','NGN','succeeded',100,0,now(),'charge_ref_bad_8'),
 ('20000000-0000-4000-8000-000000000009','20000000-0000-4000-8000-000000000009',
  '20000000-0000-4000-8000-000000000003','paystack','NGN','succeeded',100,0,now(),'charge_ref_bad_9');

-- Null commission and an inconsistent fee cannot satisfy the payout snapshot.
DO $snapshot_constraints$
BEGIN
 BEGIN
  INSERT INTO public.driver_payout_transfers(
   id,reference,purpose,booking_id,driver_id,payment_attempt_id,fare_quote_id,
   gross_fare,platform_fee,driver_net,commission_rate,amount_kobo,status
  ) VALUES (
   '20000000-0000-4000-8000-000000000008','tmv_bad_snapshot_null_rate',
   'trip_earnings','20000000-0000-4000-8000-000000000008',
   '20000000-0000-4000-8000-000000000002',
   '20000000-0000-4000-8000-000000000008',
   '20000000-0000-4000-8000-000000000008',
   100,20,80,null,8000,'prepared'
  );
  RAISE EXCEPTION 'Null commission rate was accepted';
 EXCEPTION WHEN check_violation THEN NULL;
 END;
 BEGIN
  INSERT INTO public.driver_payout_transfers(
   id,reference,purpose,booking_id,driver_id,payment_attempt_id,fare_quote_id,
   gross_fare,platform_fee,driver_net,commission_rate,amount_kobo,status
  ) VALUES (
   '20000000-0000-4000-8000-000000000009','tmv_bad_snapshot_fee',
   'trip_earnings','20000000-0000-4000-8000-000000000009',
   '20000000-0000-4000-8000-000000000002',
   '20000000-0000-4000-8000-000000000009',
   '20000000-0000-4000-8000-000000000009',
   100,19,81,0.20,8100,'prepared'
  );
  RAISE EXCEPTION 'Fee inconsistent with commission rate was accepted';
 EXCEPTION WHEN check_violation THEN NULL;
 END;
END
$snapshot_constraints$;

-- A delayed pending event after a failed transfer is safely ignored.
INSERT INTO public.driver_payout_transfers(
 id,reference,purpose,booking_id,driver_id,amount_kobo,status
) VALUES (
 '20000000-0000-4000-8000-000000000007','tmv_failed_transfer_200000000007',
 'cancellation_compensation',null,
 '20000000-0000-4000-8000-000000000002',8000,'failed'
);
SELECT public.record_paystack_driver_transfer_event(
 'tmv_failed_transfer_200000000007','pending','trf_failed_200000000007',null,null
);
DO $failed_stale$
DECLARE v_status text;
BEGIN
 SELECT status INTO v_status FROM public.driver_payout_transfers
 WHERE reference='tmv_failed_transfer_200000000007';
 IF v_status<>'failed' THEN RAISE EXCEPTION 'A stale pending event reopened a failed payout'; END IF;
END
$failed_stale$;

-- Duplicate success must not create a second ledger row.
SELECT public.record_paystack_driver_transfer_event(
 'tmv_trip_earnings_200000000001','success','trf_200000000001',now(),null
);

SELECT public.record_paystack_driver_transfer_event(
 'tmv_trip_earnings_200000000001','reversed','trf_200000000001',now(),null
);

DO $reversal$
DECLARE v_count integer; v_status text; v_reversals integer;
BEGIN
 SELECT count(*),max(provider_status) INTO v_count,v_status
 FROM public.driver_payout_ledger
 WHERE booking_id='20000000-0000-4000-8000-000000000001'
   AND provider_reference='tmv_trip_earnings_200000000001';
 SELECT count(*) INTO v_reversals FROM public.driver_payout_reversals
 WHERE transfer_reference='tmv_trip_earnings_200000000001';
 IF v_count<>1 OR v_status<>'reversed' OR v_reversals<>1 THEN
  RAISE EXCEPTION 'Reversal did not adjust the ledger exactly once';
 END IF;
END
$reversal$;

-- Replayed reversal and stale pending events must remain idempotent.
SELECT public.record_paystack_driver_transfer_event(
 'tmv_trip_earnings_200000000001','reversed','trf_200000000001',now(),null
);
SELECT public.record_paystack_driver_transfer_event(
 'tmv_trip_earnings_200000000001','pending','trf_200000000001',null,null
);

DO $final$
DECLARE v_count integer; v_reversals integer; v_transfer_status text; v_ledger_status text;
 v_statement jsonb;
BEGIN
 SELECT count(*),max(provider_status) INTO v_count,v_ledger_status
 FROM public.driver_payout_ledger
 WHERE booking_id='20000000-0000-4000-8000-000000000001';
 SELECT count(*) INTO v_reversals FROM public.driver_payout_reversals
 WHERE transfer_reference='tmv_trip_earnings_200000000001';
 SELECT status INTO v_transfer_status FROM public.driver_payout_transfers
 WHERE reference='tmv_trip_earnings_200000000001';
 IF v_count<>1 OR v_reversals<>1 OR v_transfer_status<>'reversed' OR v_ledger_status<>'reversed' THEN
  RAISE EXCEPTION 'Duplicate or stale provider events changed the final payout state';
 END IF;
 PERFORM set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000002',true);
 v_statement:=public.driver_get_my_earnings_statement(50);
 IF (v_statement->'totals'->>'verified_net_paid')::numeric<>0
    OR (v_statement->'totals'->>'reversed_net')::numeric<>80
    OR (v_statement->'totals'->>'verified_count')::integer<>0
    OR (v_statement->'totals'->>'reversed_count')::integer<>1 THEN
  RAISE EXCEPTION 'Driver earnings statement did not separate reversed net from verified net paid';
 END IF;
END
$final$;
ROLLBACK;
