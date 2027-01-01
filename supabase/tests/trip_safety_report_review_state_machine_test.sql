\set ON_ERROR_STOP on
BEGIN;

DO $roles$
BEGIN
  CREATE ROLE authenticated;
EXCEPTION WHEN duplicate_object THEN NULL;
END
$roles$;
DO $roles$
BEGIN
  CREATE ROLE anon;
EXCEPTION WHEN duplicate_object THEN NULL;
END
$roles$;

CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE TABLE auth.users(id uuid PRIMARY KEY);
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid
LANGUAGE sql STABLE AS $$
  SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb
LANGUAGE sql STABLE AS $$
  SELECT coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb
$$;
CREATE OR REPLACE FUNCTION private.timovo_session_is_active() RETURNS boolean
LANGUAGE sql STABLE AS $$ SELECT true $$;
CREATE OR REPLACE FUNCTION public.assert_admin_mfa() RETURNS void
LANGUAGE plpgsql STABLE AS $$
BEGIN
  IF auth.jwt()->>'aal' IS DISTINCT FROM 'aal2' THEN
    RAISE EXCEPTION 'Administrator MFA required.' USING ERRCODE='42501';
  END IF;
END
$$;

CREATE TABLE public.admin_users(user_id uuid PRIMARY KEY REFERENCES auth.users(id));
CREATE TABLE public.trip_safety_reports(
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL,
  reporter_id uuid NOT NULL REFERENCES auth.users(id),
  reported_user_id uuid NOT NULL REFERENCES auth.users(id),
  category text NOT NULL,
  description text NOT NULL,
  status text NOT NULL DEFAULT 'open'
    CHECK(status IN ('open','under_review','resolved','dismissed')),
  admin_note text,
  created_at timestamptz NOT NULL DEFAULT now(),
  reviewed_at timestamptz,
  reviewed_by uuid REFERENCES auth.users(id),
  immediate_danger boolean NOT NULL DEFAULT false,
  triage_acknowledged_at timestamptz,
  triage_acknowledged_by uuid REFERENCES auth.users(id)
);
CREATE TABLE public.notifications(
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id uuid NOT NULL,
  notification_type text NOT NULL,
  title text NOT NULL,
  body text NOT NULL
);

INSERT INTO auth.users(id) VALUES
 ('10000000-0000-4000-8000-000000000001'),
 ('20000000-0000-4000-8000-000000000002'),
 ('30000000-0000-4000-8000-000000000003');
INSERT INTO public.admin_users(user_id) VALUES ('10000000-0000-4000-8000-000000000001');
INSERT INTO public.trip_safety_reports(id,booking_id,reporter_id,reported_user_id,category,description)
VALUES
 ('40000000-0000-4000-8000-000000000004','50000000-0000-4000-8000-000000000005',
  '20000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000003',
  'unsafe_driving','Synthetic report for status transition test.');

\ir ../migrations/20270101000900_audit_and_lock_trip_safety_report_review_states.sql

GRANT USAGE ON SCHEMA public,auth,private TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid(),auth.jwt(),private.timovo_session_is_active(),public.assert_admin_mfa() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_review_trip_safety_report(uuid,text,text) TO authenticated;

SELECT set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
SET LOCAL ROLE authenticated;

DO $transition_tests$
DECLARE v_result jsonb;
BEGIN
  v_result:=public.admin_review_trip_safety_report(
    '40000000-0000-4000-8000-000000000004','under_review','Initial safety triage'
  );
  IF v_result->>'status'<>'under_review' THEN
    RAISE EXCEPTION 'Open report did not move to under_review';
  END IF;

  v_result:=public.admin_review_trip_safety_report(
    '40000000-0000-4000-8000-000000000004','resolved','Review completed'
  );
  IF v_result->>'status'<>'resolved' THEN
    RAISE EXCEPTION 'Under-review report did not resolve';
  END IF;

  BEGIN
    PERFORM public.admin_review_trip_safety_report(
      '40000000-0000-4000-8000-000000000004','under_review','Attempted reopening'
    );
    RAISE EXCEPTION 'Resolved report was reopened';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM NOT LIKE 'A closed safety report cannot be reopened%' THEN RAISE; END IF;
  END;

  BEGIN
    PERFORM public.admin_review_trip_safety_report(
      '40000000-0000-4000-8000-000000000004','dismissed','Attempted terminal rewrite'
    );
    RAISE EXCEPTION 'Resolved report changed to dismissed';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM NOT LIKE 'A closed safety report cannot be reopened%' THEN RAISE; END IF;
  END;
END
$transition_tests$;

RESET ROLE;

DO $audit_tests$
DECLARE v_count integer; v_previous text; v_new text;
BEGIN
  SELECT count(*) INTO v_count
  FROM private.trip_safety_report_status_events
  WHERE report_id='40000000-0000-4000-8000-000000000004';
  IF v_count<>2 THEN RAISE EXCEPTION 'Expected two immutable status events, found %',v_count; END IF;

  SELECT previous_status,new_status INTO v_previous,v_new
  FROM private.trip_safety_report_status_events
  WHERE report_id='40000000-0000-4000-8000-000000000004'
  ORDER BY changed_at,id LIMIT 1;
  IF v_previous<>'open' OR v_new<>'under_review' THEN
    RAISE EXCEPTION 'First status audit event is incorrect';
  END IF;

  IF has_table_privilege('authenticated','private.trip_safety_report_status_events','SELECT')
     OR has_table_privilege('authenticated','private.trip_safety_report_status_events','UPDATE')
     OR has_table_privilege('authenticated','private.trip_safety_report_status_events','DELETE') THEN
    RAISE EXCEPTION 'Authenticated users must not read or mutate private safety status audit';
  END IF;

  IF (SELECT count(*) FROM public.notifications WHERE user_id='20000000-0000-4000-8000-000000000002')<>2 THEN
    RAISE EXCEPTION 'Reporter was not notified of both valid status changes';
  END IF;
END
$audit_tests$;

ROLLBACK;
