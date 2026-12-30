\set ON_ERROR_STOP on
DO $test$
DECLARE v_result jsonb; v_failed boolean;
BEGIN
  PERFORM set_config('request.jwt.claim.sub','90000000-0000-4000-8000-000000000001',true);
  PERFORM set_config('request.jwt.claim.session_id','88888888-8888-4888-8888-888888888888',true);
  IF private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'A revoked or unknown passenger session was treated as active';
  END IF;
  v_failed := false;
  BEGIN
    PERFORM public.customer_accept_driver_offer('20000000-0000-4000-8000-000000000001');
  EXCEPTION WHEN OTHERS THEN v_failed := true;
  END;
  IF NOT v_failed THEN RAISE EXCEPTION 'Acceptance RPC allowed a revoked session'; END IF;
  PERFORM set_config('request.jwt.claim.session_id','99999999-9999-4999-8999-999999999999',true);
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'A current passenger session was rejected';
  END IF;
  PERFORM set_config('test.service_area_ready','false',true);
  v_failed := false;
  BEGIN
    PERFORM public.customer_accept_driver_offer('20000000-0000-4000-8000-000000000001');
  EXCEPTION WHEN OTHERS THEN v_failed := true;
  END;
  IF NOT v_failed THEN RAISE EXCEPTION 'A booking was assigned while city/service compliance was not ready'; END IF;
  IF (SELECT status FROM public.bookings WHERE id='10000000-0000-4000-8000-000000000001') <> 'pending' THEN
    RAISE EXCEPTION 'A compliance-blocked acceptance changed the booking';
  END IF;
  PERFORM set_config('test.service_area_ready','true',true);
  v_result := public.customer_accept_driver_offer('20000000-0000-4000-8000-000000000001');
  IF v_result->>'status' <> 'accepted'
     OR (v_result->>'agreed_fare')::numeric <> 2750
     OR v_result->>'vehicle_id' <> 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' THEN
    RAISE EXCEPTION 'Acceptance did not preserve the original driver quote and selected vehicle: %',v_result;
  END IF;
  IF (SELECT status FROM public.bookings WHERE id='10000000-0000-4000-8000-000000000001') <> 'accepted'
     OR (SELECT is_available FROM public.drivers WHERE id='11111111-1111-4111-8111-111111111111') IS DISTINCT FROM false
     OR (SELECT status FROM public.driver_offers WHERE id='20000000-0000-4000-8000-000000000001') <> 'accepted'
     OR (SELECT status FROM public.driver_offers WHERE id='20000000-0000-4000-8000-000000000002') <> 'rejected' THEN
    RAISE EXCEPTION 'Acceptance did not atomically assign the driver and close competing offers';
  END IF;

  v_failed := false;
  BEGIN
    PERFORM public.customer_accept_driver_offer('20000000-0000-4000-8000-000000000003');
  EXCEPTION WHEN OTHERS THEN v_failed := true;
  END;
  IF NOT v_failed THEN RAISE EXCEPTION 'A different passenger was allowed to accept the booking'; END IF;

  v_failed := false;
  BEGIN
    PERFORM public.customer_accept_driver_offer('20000000-0000-4000-8000-000000000004');
  EXCEPTION WHEN OTHERS THEN v_failed := true;
  END;
  IF NOT v_failed THEN RAISE EXCEPTION 'A vehicle of the wrong type was accepted'; END IF;

  v_failed := false;
  BEGIN
    PERFORM public.customer_accept_driver_offer('20000000-0000-4000-8000-000000000005');
  EXCEPTION WHEN OTHERS THEN v_failed := true;
  END;
  IF NOT v_failed THEN RAISE EXCEPTION 'An unavailable driver was accepted'; END IF;

  v_failed := false;
  BEGIN
    PERFORM public.customer_accept_driver_offer('20000000-0000-4000-8000-000000000006');
  EXCEPTION WHEN OTHERS THEN v_failed := true;
  END;
  IF NOT v_failed THEN RAISE EXCEPTION 'An offer with stale driver presence was accepted'; END IF;

  IF EXISTS (SELECT 1 FROM public.bookings WHERE id IN (
      '10000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000003',
      '10000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000005')
      AND status <> 'pending') THEN
    RAISE EXCEPTION 'A rejected acceptance attempt changed its booking';
  END IF;

  v_failed := false;
  BEGIN
    UPDATE public.bookings SET agreed_fare=1 WHERE id='10000000-0000-4000-8000-000000000001';
  EXCEPTION WHEN OTHERS THEN v_failed := true;
  END;
  IF NOT v_failed THEN RAISE EXCEPTION 'Accepted fare was not locked against later edits'; END IF;
END
$test$;
