-- End-to-end RLS check against the schema-only production snapshot.
-- Run after both single-session migrations and single_session_guard_assertions.sql.
BEGIN;

INSERT INTO auth.users(id,aud,role,email)
VALUES ('cccccccc-cccc-4ccc-8ccc-cccccccccccc','authenticated','authenticated','timovo-rls-probe@example.invalid')
ON CONFLICT (id) DO NOTHING;

INSERT INTO auth.sessions(id,user_id)
VALUES ('22222222-2222-4222-8222-222222222222','cccccccc-cccc-4ccc-8ccc-cccccccccccc')
ON CONFLICT (id) DO UPDATE SET user_id=EXCLUDED.user_id;

SELECT set_config('request.jwt.claim.sub','cccccccc-cccc-4ccc-8ccc-cccccccccccc',true);
SELECT set_config('request.jwt.claims','{"session_id":"22222222-2222-4222-8222-222222222222"}',true);

SET LOCAL ROLE authenticated;
DO $test$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*) INTO v_count FROM public.timovo_session_rls_probe;
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'A valid session could not read the RLS probe row';
  END IF;
  INSERT INTO public.timovo_session_rls_probe(id,marker)
  VALUES (2,'created by active session');
END;
$test$;
RESET ROLE;

-- Revoke the row backing this JWT. The JWT claims remain unchanged.
DELETE FROM auth.sessions WHERE id='22222222-2222-4222-8222-222222222222';
SET LOCAL ROLE authenticated;
DO $test$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*) INTO v_count FROM public.timovo_session_rls_probe;
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'A revoked session could still read protected rows';
  END IF;

  BEGIN
    INSERT INTO public.timovo_session_rls_probe(id,marker)
    VALUES (3,'must be rejected');
    RAISE EXCEPTION 'A revoked session unexpectedly inserted a protected row';
  EXCEPTION
    WHEN insufficient_privilege THEN
      NULL;
  END;
END;
$test$;
RESET ROLE;

-- A newly active session for the same account must regain normal access.
INSERT INTO auth.sessions(id,user_id)
VALUES ('33333333-3333-4333-8333-333333333333','cccccccc-cccc-4ccc-8ccc-cccccccccccc');
SELECT set_config('request.jwt.claims','{"session_id":"33333333-3333-4333-8333-333333333333"}',true);
SET LOCAL ROLE authenticated;
DO $test$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*) INTO v_count FROM public.timovo_session_rls_probe;
  IF v_count <> 2 THEN
    RAISE EXCEPTION 'The replacement active session could not read protected rows';
  END IF;
  INSERT INTO public.timovo_session_rls_probe(id,marker)
  VALUES (3,'created by replacement session');
END;
$test$;
RESET ROLE;

DELETE FROM auth.sessions WHERE user_id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
DELETE FROM auth.users WHERE id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
COMMIT;
