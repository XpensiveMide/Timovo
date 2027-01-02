\set ON_ERROR_STOP on
BEGIN;

DO $roles$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN
    CREATE ROLE authenticated NOLOGIN;
  END IF;
END
$roles$;

CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE OR REPLACE FUNCTION auth.uid()
RETURNS uuid LANGUAGE sql STABLE SET search_path=''
AS $$ SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
CREATE OR REPLACE FUNCTION auth.jwt()
RETURNS jsonb LANGUAGE sql STABLE SET search_path=''
AS $$ SELECT coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb $$;
CREATE OR REPLACE FUNCTION private.timovo_session_is_active()
RETURNS boolean LANGUAGE sql STABLE SET search_path=''
AS $$ SELECT coalesce(current_setting('timovo.session_active',true),'false')='true' $$;

CREATE TABLE public.admin_users(user_id uuid PRIMARY KEY);
INSERT INTO public.admin_users VALUES ('10000000-0000-4000-8000-000000000001');

CREATE TABLE public.driver_payout_ledger(id integer,driver_id uuid);
CREATE TABLE public.driver_payout_transfers(id integer,driver_id uuid);
CREATE TABLE public.driver_payout_recipients(id integer,driver_id uuid);
CREATE TABLE public.driver_payment_disputes(id integer,driver_id uuid);
CREATE TABLE public.driver_cancellation_compensations(id integer,driver_id uuid);
CREATE TABLE public.trip_refund_requests(id integer,driver_id uuid);

DO $setup$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'driver_payout_ledger','driver_payout_transfers','driver_payout_recipients',
    'driver_payment_disputes','driver_cancellation_compensations','trip_refund_requests'
  ] LOOP
    EXECUTE format('INSERT INTO public.%I VALUES (1,''20000000-0000-4000-8000-000000000002'')',t);
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY',t);
    -- Deliberately broad permissive admin policy models the OR-composition risk.
    EXECUTE format('CREATE POLICY broad_admin_read ON public.%I FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid())))',t);
    EXECUTE format('CREATE POLICY owner_read ON public.%I FOR SELECT TO authenticated USING (driver_id=(SELECT auth.uid()))',t);
    EXECUTE format('GRANT SELECT ON public.%I TO authenticated',t);
  END LOOP;
END
$setup$;

GRANT USAGE ON SCHEMA auth,private TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid(),auth.jwt(),private.timovo_session_is_active() TO authenticated;
GRANT SELECT ON public.admin_users TO authenticated;

\ir ../migrations/20270101000200_enforce_financial_read_restrictions.sql

SET LOCAL ROLE authenticated;
DO $test$
DECLARE t text; n integer;
BEGIN
  -- Admin AAL1 is denied even though broad permissive policies allow all rows.
  PERFORM set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
  PERFORM set_config('request.jwt.claims','{"aal":"aal1"}',true);
  PERFORM set_config('timovo.session_active','true',true);
  FOREACH t IN ARRAY ARRAY[
    'driver_payout_ledger','driver_payout_transfers','driver_payout_recipients',
    'driver_payment_disputes','driver_cancellation_compensations','trip_refund_requests'
  ] LOOP
    EXECUTE format('SELECT count(*) FROM public.%I',t) INTO n;
    IF n<>0 THEN RAISE EXCEPTION 'AAL1 admin unexpectedly read % (% rows)',t,n; END IF;
  END LOOP;

  -- Admin AAL2 with active session can read under the existing admin policy.
  PERFORM set_config('request.jwt.claims','{"aal":"aal2"}',true);
  FOREACH t IN ARRAY ARRAY[
    'driver_payout_ledger','driver_payout_transfers','driver_payout_recipients',
    'driver_payment_disputes','driver_cancellation_compensations','trip_refund_requests'
  ] LOOP
    EXECUTE format('SELECT count(*) FROM public.%I',t) INTO n;
    IF n<>1 THEN RAISE EXCEPTION 'AAL2 admin should read % (got %)',t,n; END IF;
  END LOOP;

  -- Ordinary driver AAL1 can still read their own row while session is active.
  PERFORM set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000002',true);
  PERFORM set_config('request.jwt.claims','{"aal":"aal1"}',true);
  FOREACH t IN ARRAY ARRAY[
    'driver_payout_ledger','driver_payout_transfers','driver_payout_recipients',
    'driver_payment_disputes','driver_cancellation_compensations','trip_refund_requests'
  ] LOOP
    EXECUTE format('SELECT count(*) FROM public.%I',t) INTO n;
    IF n<>1 THEN RAISE EXCEPTION 'Owner should read own % row (got %)',t,n; END IF;
  END LOOP;

  -- A revoked/inactive session blocks even an otherwise valid owner read.
  PERFORM set_config('timovo.session_active','false',true);
  FOREACH t IN ARRAY ARRAY[
    'driver_payout_ledger','driver_payout_transfers','driver_payout_recipients',
    'driver_payment_disputes','driver_cancellation_compensations','trip_refund_requests'
  ] LOOP
    EXECUTE format('SELECT count(*) FROM public.%I',t) INTO n;
    IF n<>0 THEN RAISE EXCEPTION 'Inactive session unexpectedly read % (% rows)',t,n; END IF;
  END LOOP;
END
$test$;
RESET ROLE;
ROLLBACK;
