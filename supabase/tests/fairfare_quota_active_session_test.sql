-- Disposable PostgreSQL only. Never run against hosted data.
BEGIN;
CREATE SCHEMA auth;
CREATE SCHEMA private;
CREATE ROLE fairfare_test_user NOLOGIN;
CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$
  SELECT nullif(current_setting('request.test_user', true), '')::uuid
$$;
CREATE FUNCTION private.timovo_session_is_active() RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT coalesce(nullif(current_setting('request.test_active', true), '')::boolean, false)
$$;
CREATE TABLE private.fairfare_route_rate_limits (
  user_id uuid PRIMARY KEY,
  window_start timestamptz NOT NULL,
  request_count integer NOT NULL
);
-- Deliberately unguarded baseline; the migration must replace it.
CREATE FUNCTION public.fairfare_consume_route_quota() RETURNS boolean
LANGUAGE sql SECURITY DEFINER AS $$ SELECT true $$;
REVOKE ALL ON FUNCTION public.fairfare_consume_route_quota() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fairfare_consume_route_quota() TO fairfare_test_user;
\i supabase/migrations/20261226163900_fairfare_quota_active_session.sql
DO $$
DECLARE i integer; v boolean; n integer;
BEGIN
  IF NOT has_function_privilege('fairfare_test_user','public.fairfare_consume_route_quota()','EXECUTE')
     OR EXISTS (SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a WHERE p.oid='public.fairfare_consume_route_quota()'::regprocedure AND a.grantee=0 AND a.privilege_type='EXECUTE') THEN
    RAISE EXCEPTION 'Migration changed expected execute privileges';
  END IF;
  IF (SELECT prosecdef FROM pg_proc WHERE oid='public.fairfare_consume_route_quota()'::regprocedure) IS NOT TRUE THEN
    RAISE EXCEPTION 'Security definer lost';
  END IF;
  PERFORM set_config('request.test_user','',true);
  PERFORM set_config('request.test_active','true',true);
  IF public.fairfare_consume_route_quota() THEN RAISE EXCEPTION 'Anonymous request accepted'; END IF;
  PERFORM set_config('request.test_user','11111111-1111-4111-8111-111111111111',true);
  PERFORM set_config('request.test_active','false',true);
  IF public.fairfare_consume_route_quota() THEN RAISE EXCEPTION 'Revoked session accepted'; END IF;
  IF EXISTS (SELECT FROM private.fairfare_route_rate_limits) THEN RAISE EXCEPTION 'Denied request consumed quota'; END IF;
  PERFORM set_config('request.test_active','true',true);
  FOR i IN 1..11 LOOP
    v := public.fairfare_consume_route_quota();
    IF v IS DISTINCT FROM (i <= 10) THEN RAISE EXCEPTION 'Wrong quota decision at %',i; END IF;
  END LOOP;
  PERFORM set_config('request.test_user','22222222-2222-4222-8222-222222222222',true);
  IF NOT public.fairfare_consume_route_quota() THEN RAISE EXCEPTION 'Second user did not receive independent quota'; END IF;
  SELECT count(*) INTO n FROM private.fairfare_route_rate_limits;
  IF n <> 2 THEN RAISE EXCEPTION 'Unexpected number of quota rows: %',n; END IF;
  UPDATE private.fairfare_route_rate_limits SET window_start=clock_timestamp()-interval '2 minutes'
    WHERE user_id=auth.uid();
  IF NOT public.fairfare_consume_route_quota() THEN RAISE EXCEPTION 'Expired quota did not reset'; END IF;
END $$;
ROLLBACK;
