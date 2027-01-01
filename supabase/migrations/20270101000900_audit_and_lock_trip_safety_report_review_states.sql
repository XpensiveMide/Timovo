BEGIN;

CREATE TABLE IF NOT EXISTS private.trip_safety_report_status_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  report_id uuid NOT NULL REFERENCES public.trip_safety_reports(id) ON DELETE RESTRICT,
  previous_status text NOT NULL CHECK (previous_status IN ('open','under_review','resolved','dismissed')),
  new_status text NOT NULL CHECK (new_status IN ('open','under_review','resolved','dismissed')),
  changed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  admin_note text,
  changed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  CONSTRAINT trip_safety_report_status_events_transition_check CHECK (
    (previous_status='open' AND new_status IN ('under_review','resolved','dismissed'))
    OR (previous_status='under_review' AND new_status IN ('resolved','dismissed'))
  ),
  CONSTRAINT trip_safety_report_status_events_note_length CHECK (
    admin_note IS NULL OR char_length(admin_note)<=2000
  )
);

CREATE INDEX IF NOT EXISTS trip_safety_report_status_events_report_idx
  ON private.trip_safety_report_status_events(report_id,changed_at DESC);

ALTER TABLE private.trip_safety_report_status_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.trip_safety_report_status_events FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.admin_review_trip_safety_report(
  p_report_id uuid,
  p_status text,
  p_admin_note text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_row public.trip_safety_reports%rowtype;
  v_previous_status text;
  v_note text;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE='42501';
  END IF;

  PERFORM public.assert_admin_mfa();

  IF v_user IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.admin_users a WHERE a.user_id=v_user
  ) THEN
    RAISE EXCEPTION 'Administrator access required.' USING ERRCODE='42501';
  END IF;

  IF p_report_id IS NULL OR p_status IS NULL
     OR p_status NOT IN ('under_review','resolved','dismissed') THEN
    RAISE EXCEPTION 'Choose a valid safety report and review status.';
  END IF;

  IF p_admin_note IS NOT NULL AND pg_catalog.char_length(p_admin_note)>2000 THEN
    RAISE EXCEPTION 'Admin note is too long.';
  END IF;

  SELECT * INTO v_row
  FROM public.trip_safety_reports
  WHERE id=p_report_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Safety report not found.';
  END IF;

  v_previous_status:=v_row.status;
  v_note:=pg_catalog.nullif(pg_catalog.btrim(p_admin_note),'');

  IF v_previous_status IN ('resolved','dismissed')
     AND p_status IS DISTINCT FROM v_previous_status THEN
    RAISE EXCEPTION 'A closed safety report cannot be reopened or changed to another closed state.';
  END IF;

  IF v_previous_status='under_review'
     AND p_status='under_review' THEN
    NULL;
  ELSIF v_previous_status='open'
     AND p_status NOT IN ('under_review','resolved','dismissed') THEN
    RAISE EXCEPTION 'Invalid safety report status transition.';
  ELSIF v_previous_status='under_review'
     AND p_status NOT IN ('resolved','dismissed') THEN
    RAISE EXCEPTION 'Invalid safety report status transition.';
  ELSIF v_previous_status NOT IN ('open','under_review','resolved','dismissed') THEN
    RAISE EXCEPTION 'Unknown existing safety report status; review is blocked.';
  END IF;

  UPDATE public.trip_safety_reports
  SET status=p_status,
      admin_note=v_note,
      reviewed_at=pg_catalog.now(),
      reviewed_by=v_user
  WHERE id=p_report_id
  RETURNING * INTO v_row;

  IF v_previous_status IS DISTINCT FROM v_row.status THEN
    INSERT INTO private.trip_safety_report_status_events(
      report_id,previous_status,new_status,changed_by,admin_note
    ) VALUES (
      v_row.id,v_previous_status,v_row.status,v_user,v_note
    );

    INSERT INTO public.notifications(user_id,notification_type,title,body)
    VALUES (
      v_row.reporter_id,
      'safety_report_update',
      'Safety report updated',
      'Your report status is now ' || pg_catalog.replace(v_row.status,'_',' ') || '.'
    );
  END IF;

  RETURN pg_catalog.jsonb_build_object('report_id',v_row.id,'status',v_row.status);
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_review_trip_safety_report(uuid,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_review_trip_safety_report(uuid,text,text) TO authenticated;

COMMIT;
