-- Minimal PostgreSQL integration fixture for the single-session migrations.
-- This is an isolated CI database, not a substitute for testing the full TIMOVO schema.
DO $roles$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
END;
$roles$;

CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE SCHEMA IF NOT EXISTS storage;

CREATE TABLE auth.users (id uuid PRIMARY KEY, aud text, role text, email text UNIQUE);
CREATE TABLE auth.sessions (id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES auth.users(id));
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$
  SELECT nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb, '{}'::jsonb)
$$;

CREATE TABLE public.session_fixture (id integer PRIMARY KEY);
ALTER TABLE public.session_fixture ENABLE ROW LEVEL SECURITY;
CREATE POLICY fixture_owner_policy ON public.session_fixture FOR ALL TO authenticated USING (true) WITH CHECK (true);

CREATE TABLE storage.objects (id integer PRIMARY KEY, name text);
ALTER TABLE storage.objects ENABLE ROW LEVEL SECURITY;
CREATE POLICY fixture_storage_policy ON storage.objects FOR ALL TO authenticated USING (true) WITH CHECK (true);

CREATE OR REPLACE FUNCTION public.fixture_plpgsql(p_value integer)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
AS $function$
BEGIN
  RETURN p_value + 1;
END;
$function$;

CREATE OR REPLACE FUNCTION public.fixture_compact_plpgsql(p_value integer)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
AS $function$ DECLARE v_result integer; BEGIN v_result := p_value + 2; RETURN v_result; END; $function$;

CREATE OR REPLACE FUNCTION public.fixture_sql_table()
RETURNS TABLE(result integer)
LANGUAGE sql
SECURITY DEFINER
AS $function$
  SELECT 42;
$function$;

CREATE OR REPLACE FUNCTION public.fixture_sql_scalar()
RETURNS integer
LANGUAGE sql
SECURITY DEFINER
AS $function$
  SELECT 42;
$function$;

CREATE OR REPLACE FUNCTION public.fixture_sql_setof()
RETURNS SETOF integer
LANGUAGE sql
SECURITY DEFINER
AS $function$
  SELECT generate_series(1, 2);
$function$;

CREATE OR REPLACE FUNCTION public.get_public_trip_share(p_token text)
RETURNS text
LANGUAGE sql
SECURITY DEFINER
AS $function$
  SELECT p_token;
$function$;

GRANT USAGE ON SCHEMA public TO authenticated;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO authenticated;
GRANT USAGE ON SCHEMA auth TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid() TO authenticated;
GRANT EXECUTE ON FUNCTION auth.jwt() TO authenticated;
