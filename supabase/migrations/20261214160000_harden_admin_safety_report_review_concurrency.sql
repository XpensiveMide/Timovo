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
BEGIN
  PERFORM public.assert_admin_mfa();

  IF v_user IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.admin_users a WHERE a.user_id = v_user
  ) THEN
    RAISE EXCEPTION 'Administrator access required.' USING ERRCODE = '42501';
  END IF;

  IF p_report_id IS NULL OR p_status IS NULL
     OR p_status NOT IN ('under_review','resolved','dismissed') THEN
    RAISE EXCEPTION 'Choose a valid safety report and review status.';
  END IF;

  IF p_admin_note IS NOT NULL AND pg_catalog.char_length(p_admin_note) > 2000 THEN
    RAISE EXCEPTION 'Admin note is too long.';
  END IF;

  SELECT * INTO v_row
  FROM public.trip_safety_reports
  WHERE id = p_report_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Safety report not found.';
  END IF;

  v_previous_status := v_row.status;

  UPDATE public.trip_safety_reports
  SET status = p_status,
      admin_note = pg_catalog.nullif(pg_catalog.btrim(p_admin_note), ''),
      reviewed_at = pg_catalog.now(),
      reviewed_by = v_user
  WHERE id = p_report_id
  RETURNING * INTO v_row;

  IF v_previous_status IS DISTINCT FROM v_row.status THEN
    INSERT INTO public.notifications(user_id, notification_type, title, body)
    VALUES (
      v_row.reporter_id,
      'safety_report_update',
      'Safety report updated',
      'Your report status is now ' || pg_catalog.replace(v_row.status, '_', ' ') || '.'
    );
  END IF;

  RETURN pg_catalog.jsonb_build_object('report_id', v_row.id, 'status', v_row.status);
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_review_trip_safety_report(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_review_trip_safety_report(uuid,text,text) TO authenticated;
