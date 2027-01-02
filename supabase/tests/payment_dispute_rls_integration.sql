-- Direct driver-dispute table access: owner-only drivers, active-session + MFA admins.
\set ON_ERROR_STOP on
BEGIN;
DO $roles$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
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
CREATE TABLE public.driver_payment_disputes(
 id uuid PRIMARY KEY, booking_id uuid NOT NULL, driver_id uuid NOT NULL,
 issue_type text NOT NULL, description text NOT NULL, status text NOT NULL,
 resolution_note text, resolved_by uuid, resolved_at timestamptz,
 created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.driver_payment_disputes ENABLE ROW LEVEL SECURITY;
GRANT USAGE ON SCHEMA public,auth,private TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid(),auth.jwt(),private.timovo_session_is_active() TO authenticated;
GRANT SELECT ON public.admin_users TO authenticated;
GRANT SELECT,UPDATE ON public.driver_payment_disputes TO authenticated;
INSERT INTO public.admin_users VALUES('dddddddd-dddd-4ddd-8ddd-dddddddddddd');
INSERT INTO public.driver_payment_disputes(id,booking_id,driver_id,issue_type,description,status) VALUES
 ('d0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','11111111-1111-4111-8111-111111111111','fare_not_received','Driver reports fare not received','open'),
 ('d0000000-0000-4000-8000-000000000002','b0000000-0000-4000-8000-000000000002','22222222-2222-4222-8222-222222222222','amount_mismatch','Driver reports amount mismatch','open');
\ir ../migrations/20261229090000_require_mfa_for_direct_payment_dispute_reads.sql
\ir ../migrations/20261231004000_require_active_sessions_for_financial_direct_reads.sql

-- Only the owner SELECT and MFA-protected admin ALL policies may grant
-- financial visibility. PUBLIC and inherited roles are included.
DO $policy_contract$
DECLARE n integer; rls_enabled boolean;
BEGIN
 SELECT c.relrowsecurity INTO rls_enabled FROM pg_class c JOIN pg_namespace ns ON ns.oid=c.relnamespace WHERE ns.nspname='public' AND c.relname='driver_payment_disputes';
 IF coalesce(rls_enabled,false)=false THEN RAISE EXCEPTION 'RLS disabled on driver_payment_disputes'; END IF;
 SELECT count(*) INTO n FROM pg_policies
 WHERE schemaname='public' AND tablename='driver_payment_disputes'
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
 IF n<>2 THEN RAISE EXCEPTION 'Unexpected permissive dispute read policy count: %',n; END IF;
END
$policy_contract$;

-- Driver can see only their own dispute.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
SELECT set_config('timovo.session_active','true',true);
DO $driver$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.driver_payment_disputes;
 IF n<>1 THEN RAISE EXCEPTION 'Driver should see only own dispute; saw %',n; END IF;
END
$driver$;
RESET ROLE;

-- A driver's revoked session must hide even their own dispute.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
SELECT set_config('timovo.session_active','false',true);
DO $driver_revoked$
BEGIN
 IF EXISTS(SELECT 1 FROM public.driver_payment_disputes) THEN
  RAISE EXCEPTION 'Driver with revoked session read a payment dispute';
 END IF;
END
$driver_revoked$;
RESET ROLE;

-- Unrelated accounts and administrators without MFA cannot inspect disputes.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','true',true);
DO $unrelated$
BEGIN
 IF EXISTS(SELECT 1 FROM public.driver_payment_disputes) THEN RAISE EXCEPTION 'Unrelated account read payment disputes'; END IF;
END
$unrelated$;
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','dddddddd-dddd-4ddd-8ddd-dddddddddddd',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
SELECT set_config('timovo.session_active','true',true);
DO $admin_low$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.driver_payment_disputes;
 IF n<>0 THEN RAISE EXCEPTION 'Admin without MFA read disputes; saw %',n; END IF;
 UPDATE public.driver_payment_disputes SET status='investigating' WHERE id='d0000000-0000-4000-8000-000000000001';
 GET DIAGNOSTICS n=ROW_COUNT;
 IF n<>0 THEN RAISE EXCEPTION 'Admin without MFA updated a dispute'; END IF;
END
$admin_low$;

-- aal2 does not override a revoked TIMOVO session.
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SELECT set_config('timovo.session_active','false',true);
DO $revoked$
BEGIN
 IF EXISTS(SELECT 1 FROM public.driver_payment_disputes) THEN RAISE EXCEPTION 'Revoked admin session read disputes'; END IF;
END
$revoked$;

-- Active MFA admin can inspect and update the review queue.
SELECT set_config('timovo.session_active','true',true);
DO $admin_mfa$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.driver_payment_disputes;
 IF n<>2 THEN RAISE EXCEPTION 'Active MFA admin should see all disputes; saw %',n; END IF;
 UPDATE public.driver_payment_disputes SET status='investigating'
 WHERE id='d0000000-0000-4000-8000-000000000001';
 GET DIAGNOSTICS n=ROW_COUNT;
 IF n<>1 THEN RAISE EXCEPTION 'Active MFA admin should update dispute review; updated %',n; END IF;
END
$admin_mfa$;
RESET ROLE;
ROLLBACK;
