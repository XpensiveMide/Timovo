-- Direct payout-ledger row visibility: owner-only for drivers, active-session + MFA for admins.
\set ON_ERROR_STOP on
BEGIN;
DO $roles$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon NOLOGIN; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='service_role') THEN CREATE ROLE service_role NOLOGIN; END IF;
END
$roles$;
CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $auth_uid$
 SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$auth_uid$;
CREATE OR REPLACE FUNCTION auth.role() RETURNS text LANGUAGE sql STABLE AS $auth_role$
 SELECT coalesce(current_setting('request.jwt.claim.role',true),'')
$auth_role$;
CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$
 SELECT coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,'{}'::jsonb)
$$;
CREATE OR REPLACE FUNCTION private.timovo_session_is_active() RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT coalesce(nullif(current_setting('timovo.session_active',true),''),'false')::boolean
$$;
CREATE TABLE public.admin_users(user_id uuid PRIMARY KEY);
CREATE TABLE public.drivers(id uuid PRIMARY KEY);
\ir ../migrations/20261223045000_driver_payout_recipient_onboarding.sql
\ir ../migrations/20261229150000_require_active_session_mfa_for_payout_recipient_reads.sql
-- Reproduce production's excessive authenticated grants, then verify the remediation.
GRANT TRUNCATE, REFERENCES, TRIGGER ON public.driver_payout_recipients TO authenticated;
DO $grant$ BEGIN IF current_setting('server_version_num')::integer >= 170000 THEN EXECUTE 'GRANT MAINTAIN ON public.driver_payout_recipients TO authenticated'; END IF; END $grant$;
\ir ../migrations/20261230120000_revoke_excess_payout_recipient_table_privileges.sql
DO $$
DECLARE p text;
BEGIN
 FOREACH p IN ARRAY ARRAY['INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER'] LOOP
  IF has_table_privilege('authenticated','public.driver_payout_recipients',p) THEN RAISE EXCEPTION 'Unexpected recipient privilege: %',p; END IF;
 END LOOP;
 IF NOT has_table_privilege('authenticated','public.driver_payout_recipients','SELECT') THEN RAISE EXCEPTION 'Recipient SELECT grant lost'; END IF;
 IF current_setting('server_version_num')::integer >= 170000 AND has_table_privilege('authenticated','public.driver_payout_recipients','MAINTAIN') THEN RAISE EXCEPTION 'Unexpected recipient MAINTAIN privilege'; END IF;
END $$;
CREATE TABLE public.driver_payout_ledger(
 id uuid PRIMARY KEY, booking_id uuid NOT NULL, driver_id uuid NOT NULL,
 gross_fare numeric NOT NULL, platform_fee numeric NOT NULL,
 driver_net numeric NOT NULL, provider text NOT NULL,
 provider_reference text NOT NULL, provider_status text NOT NULL,
 verified_at timestamptz NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.driver_payout_transfers(
 id uuid PRIMARY KEY, driver_id uuid NOT NULL, purpose text NOT NULL,
 status text NOT NULL, amount_kobo bigint NOT NULL
);
CREATE TABLE public.driver_cancellation_compensations(
 id uuid PRIMARY KEY, driver_id uuid NOT NULL, amount numeric NOT NULL,
 decision_status text NOT NULL
);
ALTER TABLE public.driver_payout_ledger ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.driver_payout_transfers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.driver_cancellation_compensations ENABLE ROW LEVEL SECURITY;
GRANT USAGE ON SCHEMA public,auth,private TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid(),auth.jwt(),private.timovo_session_is_active() TO authenticated;
GRANT SELECT ON public.driver_payout_ledger,public.driver_payout_transfers,public.driver_cancellation_compensations,public.admin_users TO authenticated;
INSERT INTO public.admin_users VALUES('dddddddd-dddd-4ddd-8ddd-dddddddddddd');
INSERT INTO public.drivers(id) VALUES
 ('11111111-1111-4111-8111-111111111111'),
 ('22222222-2222-4222-8222-222222222222');
INSERT INTO public.driver_payout_recipients(
 driver_id,recipient_code,bank_code,bank_name,account_name,account_number_last4,
 currency,status,confirmed_by_driver_at
) VALUES
 ('11111111-1111-4111-8111-111111111111','RCP_OWNER001','001','Test Bank','Owner Driver','1234','NGN','active',now()),
 ('22222222-2222-4222-8222-222222222222','RCP_OTHER002','002','Other Bank','Other Driver','5678','NGN','active',now());
INSERT INTO public.driver_payout_ledger(id,booking_id,driver_id,gross_fare,platform_fee,driver_net,provider,provider_reference,provider_status,verified_at) VALUES
 ('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','11111111-1111-4111-8111-111111111111',10000,1000,9000,'paystack','tmv_test_driver_0001','success',now()),
 ('a0000000-0000-4000-8000-000000000002','b0000000-0000-4000-8000-000000000002','22222222-2222-4222-8222-222222222222',12000,1200,10800,'paystack','tmv_test_driver_0002','success',now());
INSERT INTO public.driver_payout_transfers VALUES
 ('c0000000-0000-4000-8000-000000000001','11111111-1111-4111-8111-111111111111','trip_earnings','success',900000),
 ('c0000000-0000-4000-8000-000000000002','22222222-2222-4222-8222-222222222222','trip_earnings','success',1080000);
INSERT INTO public.driver_cancellation_compensations VALUES
 ('e0000000-0000-4000-8000-000000000001','11111111-1111-4111-8111-111111111111',5000,'approved'),
 ('e0000000-0000-4000-8000-000000000002','22222222-2222-4222-8222-222222222222',6000,'approved');
\ir ../migrations/20261229070000_require_mfa_for_direct_admin_payout_ledger_reads.sql
\ir ../migrations/20261229080000_require_mfa_for_direct_payout_transfer_reads.sql
\ir ../migrations/20261229100000_require_active_session_for_compensation_reads.sql
\ir ../migrations/20261231004000_require_active_sessions_for_financial_direct_reads.sql

-- Fail closed if a future permissive policy silently widens financial access.
-- Include PUBLIC and inherited role grants: PostgreSQL combines permissive policies with OR.
DO $policy_contract$
DECLARE t text; n integer;
BEGIN
 FOREACH t IN ARRAY ARRAY['driver_payout_ledger','driver_payout_transfers','driver_cancellation_compensations','driver_payout_recipients'] LOOP
  IF NOT (SELECT c.relrowsecurity FROM pg_class c JOIN pg_namespace ns ON ns.oid=c.relnamespace WHERE ns.nspname='public' AND c.relname=t) THEN
   RAISE EXCEPTION 'RLS disabled on %',t;
  END IF;
  SELECT count(*) INTO n FROM pg_policies
   WHERE schemaname='public' AND tablename=t AND permissive='PERMISSIVE'
   AND cmd IN ('ALL','SELECT')
   AND EXISTS (
    SELECT 1 FROM unnest(roles) AS policy_role(role_name)
    WHERE CASE
     WHEN role_name='public' THEN true
     WHEN role_name IN ('authenticated','anon') THEN true
     ELSE pg_has_role('authenticated',role_name::text,'MEMBER')
       OR pg_has_role('anon',role_name::text,'MEMBER')
    END
   );
  IF (t='driver_cancellation_compensations' AND n<>1) OR (t<>'driver_cancellation_compensations' AND n<>2) THEN
   RAISE EXCEPTION 'Unexpected permissive financial read policy count on %: %',t,n;
  END IF;
 END LOOP;
END
$policy_contract$;

-- Driver can read only their own payout rows.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
SELECT set_config('timovo.session_active','true',true);
DO $driver$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.driver_payout_ledger;
 IF n<>1 THEN RAISE EXCEPTION 'Driver should see only own payout ledger rows; saw %',n; END IF;
 SELECT count(*) INTO n FROM public.driver_payout_transfers;
 IF n<>1 THEN RAISE EXCEPTION 'Driver should see only own payout transfer rows; saw %',n; END IF;
 SELECT count(*) INTO n FROM public.driver_cancellation_compensations;
 IF n<>1 THEN RAISE EXCEPTION 'Driver should see only own compensation rows; saw %',n; END IF;
 SELECT count(*) INTO n FROM public.driver_payout_recipients;
 IF n<>1 THEN RAISE EXCEPTION 'Driver should see only own payout recipient; saw %',n; END IF;
END
$driver$;
SELECT set_config('timovo.session_active','false',true);
DO $driver_revoked$
BEGIN
 IF EXISTS(SELECT 1 FROM public.driver_payout_ledger) THEN
  RAISE EXCEPTION 'Driver with revoked session read payout ledger';
 END IF;
 IF EXISTS(SELECT 1 FROM public.driver_payout_transfers) THEN
  RAISE EXCEPTION 'Driver with revoked session read payout transfers';
 END IF;
 IF EXISTS(SELECT 1 FROM public.driver_cancellation_compensations) THEN
  RAISE EXCEPTION 'Driver with revoked session read compensation';
 END IF;
 IF EXISTS(SELECT 1 FROM public.driver_payout_recipients) THEN
  RAISE EXCEPTION 'Driver with revoked session read payout recipient';
 END IF;
END
$driver_revoked$;
RESET ROLE;

-- An unrelated passenger or signed-in account cannot enumerate payout rows.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);
DO $unrelated$
BEGIN
 IF EXISTS(SELECT 1 FROM public.driver_payout_ledger) THEN RAISE EXCEPTION 'Unrelated account read payout ledger'; END IF;
 IF EXISTS(SELECT 1 FROM public.driver_payout_transfers) THEN RAISE EXCEPTION 'Unrelated account read payout transfers'; END IF;
 IF EXISTS(SELECT 1 FROM public.driver_cancellation_compensations) THEN RAISE EXCEPTION 'Unrelated account read compensation'; END IF;
 IF EXISTS(SELECT 1 FROM public.driver_payout_recipients) THEN RAISE EXCEPTION 'Unrelated account read payout recipient'; END IF;
END
$unrelated$;
RESET ROLE;

-- Admin without aal2 cannot read any payout rows.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','dddddddd-dddd-4ddd-8ddd-dddddddddddd',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
SELECT set_config('timovo.session_active','true',true);
DO $admin_low$
BEGIN
 IF EXISTS(SELECT 1 FROM public.driver_payout_ledger) THEN RAISE EXCEPTION 'Admin without MFA read payout ledger'; END IF;
 IF EXISTS(SELECT 1 FROM public.driver_payout_transfers) THEN RAISE EXCEPTION 'Admin without MFA read payout transfers'; END IF;
 IF EXISTS(SELECT 1 FROM public.driver_cancellation_compensations) THEN RAISE EXCEPTION 'Admin without MFA read compensation'; END IF;
 IF EXISTS(SELECT 1 FROM public.driver_payout_recipients) THEN RAISE EXCEPTION 'Admin without MFA read payout recipient'; END IF;
END
$admin_low$;

-- MFA alone is insufficient after the TIMOVO session is revoked.
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','false',true);
DO $revoked$
BEGIN
 IF EXISTS(SELECT 1 FROM public.driver_payout_ledger) THEN RAISE EXCEPTION 'Revoked admin session read payout ledger'; END IF;
 IF EXISTS(SELECT 1 FROM public.driver_payout_transfers) THEN RAISE EXCEPTION 'Revoked admin session read payout transfers'; END IF;
 IF EXISTS(SELECT 1 FROM public.driver_cancellation_compensations) THEN RAISE EXCEPTION 'Revoked admin session read compensation'; END IF;
 IF EXISTS(SELECT 1 FROM public.driver_payout_recipients) THEN RAISE EXCEPTION 'Revoked admin session read payout recipient'; END IF;
END
$revoked$;

-- Active MFA administrator can read all ledger rows.
SELECT set_config('timovo.session_active','true',true);
DO $admin_mfa$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.driver_payout_ledger;
 IF n<>2 THEN RAISE EXCEPTION 'Active MFA admin should see all payout rows; saw %',n; END IF;
 SELECT count(*) INTO n FROM public.driver_payout_transfers;
 IF n<>2 THEN RAISE EXCEPTION 'Active MFA admin should see all payout transfer rows; saw %',n; END IF;
 IF EXISTS(SELECT 1 FROM public.driver_cancellation_compensations) THEN RAISE EXCEPTION 'Admin bypassed compensation MFA review RPC'; END IF;
 SELECT count(*) INTO n FROM public.driver_payout_recipients;
 IF n<>2 THEN RAISE EXCEPTION 'Active MFA admin should see all payout recipients; saw %',n; END IF;
END
$admin_mfa$;
RESET ROLE;
ROLLBACK;
