\\set ON_ERROR_STOP on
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
CREATE TABLE public.drivers(
  id uuid PRIMARY KEY,
  display_name text NOT NULL
);

INSERT INTO public.admin_users VALUES
 ('10000000-0000-4000-8000-000000000001');
INSERT INTO public.drivers VALUES
 ('10000000-0000-4000-8000-000000000001','Admin'),
 ('20000000-0000-4000-8000-000000000002','Driver');

ALTER TABLE public.drivers ENABLE ROW LEVEL SECURITY;

-- Reproduce the permissive policy pair that exposed the OR-composition flaw.
CREATE POLICY "Admins and drivers update permitted driver records"
ON public.drivers FOR UPDATE TO authenticated
USING (
  id = (SELECT auth.uid())
  OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid()))
)
WITH CHECK (
  id = (SELECT auth.uid())
  OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid()))
);

CREATE POLICY "Require MFA for administrator driver updates"
ON public.drivers FOR UPDATE TO authenticated
USING (
  NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid()))
  OR COALESCE((SELECT auth.jwt()->>'aal'),'aal1')='aal2'
)
WITH CHECK (
  NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid()))
  OR COALESCE((SELECT auth.jwt()->>'aal'),'aal1')='aal2'
);

CREATE POLICY drivers_owner_or_admin_select
ON public.drivers FOR SELECT TO authenticated
USING (
  id=(SELECT auth.uid())
  OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid()))
);

GRANT USAGE ON SCHEMA auth,private TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid(),auth.jwt(),private.timovo_session_is_active() TO authenticated;
GRANT SELECT,UPDATE ON public.drivers TO authenticated;
GRANT SELECT ON public.admin_users TO authenticated;

\\ir ../migrations/20270101000100_enforce_aal2_for_admin_driver_updates.sql

SET LOCAL ROLE authenticated;

DO $test$
DECLARE
  v_rows integer;
BEGIN
  -- Admin with AAL1 must not update despite the broad permissive admin policy.
  PERFORM set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
  PERFORM set_config('request.jwt.claims','{"aal":"aal1"}',true);
  PERFORM set_config('timovo.session_active','true',true);
  UPDATE public.drivers SET display_name='Admin AAL1 blocked'
  WHERE id='10000000-0000-4000-8000-000000000001';
  GET DIAGNOSTICS v_rows=ROW_COUNT;
  IF v_rows<>0 THEN RAISE EXCEPTION 'Admin AAL1 unexpectedly updated driver row'; END IF;

  -- Admin with AAL2 and an active TIMOVO session can update.
  PERFORM set_config('request.jwt.claims','{"aal":"aal2"}',true);
  UPDATE public.drivers SET display_name='Admin AAL2 allowed'
  WHERE id='10000000-0000-4000-8000-000000000001';
  GET DIAGNOSTICS v_rows=ROW_COUNT;
  IF v_rows<>1 THEN RAISE EXCEPTION 'Admin AAL2 update should succeed'; END IF;

  -- An ordinary driver can still update their own permitted fields at AAL1.
  PERFORM set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000002',true);
  PERFORM set_config('request.jwt.claims','{"aal":"aal1"}',true);
  UPDATE public.drivers SET display_name='Driver self update'
  WHERE id='20000000-0000-4000-8000-000000000002';
  GET DIAGNOSTICS v_rows=ROW_COUNT;
  IF v_rows<>1 THEN RAISE EXCEPTION 'Ordinary driver self-update was unexpectedly blocked'; END IF;

  -- Admin AAL2 without a live TIMOVO session must also be blocked.
  PERFORM set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
  PERFORM set_config('request.jwt.claims','{"aal":"aal2"}',true);
  PERFORM set_config('timovo.session_active','false',true);
  UPDATE public.drivers SET display_name='Admin revoked session blocked'
  WHERE id='10000000-0000-4000-8000-000000000001';
  GET DIAGNOSTICS v_rows=ROW_COUNT;
  IF v_rows<>0 THEN RAISE EXCEPTION 'Admin with inactive session unexpectedly updated driver row'; END IF;
END
$test$;

RESET ROLE;
ROLLBACK;
