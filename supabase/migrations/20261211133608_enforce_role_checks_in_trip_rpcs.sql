DO $migration$
DECLARE
  v_signature text;
  v_oid oid;
  v_definition text;
  v_position integer;
  v_guard text;
BEGIN
  FOREACH v_signature IN ARRAY ARRAY[
    'public.customer_accept_driver_offer(uuid)',
    'public.customer_cancel_assigned_booking(uuid,text)',
    'public.customer_cancel_pending_booking(uuid,text)',
    'public.customer_get_assigned_driver_details(uuid)',
    'public.customer_get_driver_offer_summary(uuid,uuid)'
  ] LOOP
    v_oid := to_regprocedure(v_signature);
    IF v_oid IS NULL THEN
      RAISE EXCEPTION 'Expected passenger function missing: %', v_signature;
    END IF;
    v_definition := pg_get_functiondef(v_oid);
    v_position := strpos(v_definition, 'begin');
    IF v_position = 0 THEN
      RAISE EXCEPTION 'Could not locate function body: %', v_signature;
    END IF;
    v_guard := E'begin\n  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid()))\n     OR EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = (SELECT auth.uid())) THEN\n    RAISE EXCEPTION ''Only passenger accounts can use this action'' USING ERRCODE = ''42501'';\n  END IF;\n';
    v_definition := substring(v_definition FROM 1 FOR v_position - 1) || v_guard || substring(v_definition FROM v_position + 5);
    EXECUTE v_definition;
  END LOOP;

  FOREACH v_signature IN ARRAY ARRAY[
    'public.get_trip_counterpart_profile(uuid)',
    'public.get_trip_counterpart_reputation(uuid)',
    'public.submit_trip_review(uuid,integer,text)',
    'public.submit_trip_safety_report(uuid,text,text)'
  ] LOOP
    v_oid := to_regprocedure(v_signature);
    IF v_oid IS NULL THEN
      RAISE EXCEPTION 'Expected trip-participant function missing: %', v_signature;
    END IF;
    v_definition := pg_get_functiondef(v_oid);
    v_position := strpos(v_definition, 'begin');
    IF v_position = 0 THEN
      RAISE EXCEPTION 'Could not locate function body: %', v_signature;
    END IF;
    v_guard := E'begin\n  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid())) THEN\n    RAISE EXCEPTION ''Administrator accounts cannot use passenger or driver trip actions'' USING ERRCODE = ''42501'';\n  END IF;\n';
    v_definition := substring(v_definition FROM 1 FOR v_position - 1) || v_guard || substring(v_definition FROM v_position + 5);
    EXECUTE v_definition;
  END LOOP;
END
$migration$;