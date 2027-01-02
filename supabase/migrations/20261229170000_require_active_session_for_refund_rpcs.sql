-- Security-definer refund RPCs bypass table RLS, so each must independently
-- enforce TIMOVO's active-session boundary in addition to identity/MFA checks.
CREATE OR REPLACE FUNCTION public.customer_request_trip_refund(p_booking_id uuid,p_reason text)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $function$
DECLARE
 v_user uuid:=auth.uid();
 v_booking public.bookings%rowtype;
 v_payment public.trip_payment_attempts%rowtype;
 v_request_id uuid;
 v_reason text:=btrim(coalesce(p_reason,''));
BEGIN
 IF NOT private.timovo_session_is_active() THEN
  RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING errcode='42501';
 END IF;
 IF v_user IS NULL OR EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=v_user)
   OR EXISTS(SELECT 1 FROM public.drivers d WHERE d.id=v_user)
   OR NOT EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=v_user AND p.role='customer') THEN
  RAISE EXCEPTION 'Passenger account required' USING errcode='42501';
 END IF;
 IF char_length(v_reason)<5 OR char_length(v_reason)>500 THEN
  RAISE EXCEPTION 'Provide a reason between 5 and 500 characters';
 END IF;
 SELECT * INTO v_booking FROM public.bookings
 WHERE id=p_booking_id AND customer_id=v_user FOR UPDATE;
 IF NOT FOUND OR v_booking.status<>'cancelled' THEN
  RAISE EXCEPTION 'Only your cancelled bookings can be submitted for refund review';
 END IF;
 -- A later failed checkout must not hide an earlier captured payment.
 SELECT * INTO v_payment FROM public.trip_payment_attempts
 WHERE booking_id=p_booking_id
   AND payer_id=v_user
   AND provider='paystack'
   AND status IN ('succeeded','partially_refunded')
   AND amount>amount_refunded
 ORDER BY created_at DESC
 LIMIT 1
 FOR UPDATE;
 IF NOT FOUND THEN
  RAISE EXCEPTION 'No successful refundable online payment was found';
 END IF;
 INSERT INTO public.trip_refund_requests(
  payment_attempt_id,booking_id,passenger_id,amount,currency,passenger_reason
 ) VALUES (
  v_payment.id,p_booking_id,v_user,v_payment.amount-v_payment.amount_refunded,'NGN',v_reason
 ) RETURNING id INTO v_request_id;
 RETURN jsonb_build_object(
  'request_id',v_request_id,'status','requested',
  'amount',v_payment.amount-v_payment.amount_refunded,'currency','NGN'
 );
EXCEPTION WHEN unique_violation THEN
 RAISE EXCEPTION 'A refund request is already open for this payment';
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_list_trip_refund_requests(p_limit integer DEFAULT 50)
RETURNS SETOF public.trip_refund_requests
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $function$
BEGIN
 IF NOT private.timovo_session_is_active() THEN
  RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING errcode='42501';
 END IF;
 IF auth.uid() IS NULL
   OR NOT EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=auth.uid())
   OR coalesce(auth.jwt()->>'aal','aal1')<>'aal2' THEN
  RAISE EXCEPTION 'Administrator MFA required' USING errcode='42501';
 END IF;
 RETURN QUERY SELECT r.* FROM public.trip_refund_requests r
 ORDER BY CASE WHEN r.status='requested' THEN 0 ELSE 1 END,r.created_at ASC
 LIMIT greatest(1,least(coalesce(p_limit,50),100));
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_decide_trip_refund(
 p_request_id uuid,p_approve boolean,p_note text
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $function$
DECLARE v_request public.trip_refund_requests%rowtype;
BEGIN
 IF NOT private.timovo_session_is_active() THEN
  RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING errcode='42501';
 END IF;
 IF auth.uid() IS NULL
   OR NOT EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=auth.uid())
   OR coalesce(auth.jwt()->>'aal','aal1')<>'aal2' THEN
  RAISE EXCEPTION 'Administrator MFA required' USING errcode='42501';
 END IF;
 IF char_length(btrim(coalesce(p_note,'')))<5 OR char_length(btrim(coalesce(p_note,'')))>500 THEN
  RAISE EXCEPTION 'Admin decision note must be between 5 and 500 characters';
 END IF;
 SELECT * INTO v_request FROM public.trip_refund_requests
 WHERE id=p_request_id FOR UPDATE;
 IF NOT FOUND OR v_request.status<>'requested' THEN
  RAISE EXCEPTION 'Refund request is no longer awaiting review';
 END IF;
 IF p_approve THEN
  UPDATE public.trip_refund_requests SET status='approved',admin_id=auth.uid(),
   admin_note=btrim(p_note),decided_at=now(),updated_at=now()
  WHERE id=p_request_id;
  RETURN jsonb_build_object('request_id',p_request_id,'status','approved','next_step','secure_provider_submission');
 ELSE
  UPDATE public.trip_refund_requests SET status='rejected',admin_id=auth.uid(),
   admin_note=btrim(p_note),decided_at=now(),updated_at=now()
  WHERE id=p_request_id;
  RETURN jsonb_build_object('request_id',p_request_id,'status','rejected');
 END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.customer_request_trip_refund(uuid,text) FROM public,anon;
REVOKE ALL ON FUNCTION public.admin_list_trip_refund_requests(integer) FROM public,anon;
REVOKE ALL ON FUNCTION public.admin_decide_trip_refund(uuid,boolean,text) FROM public,anon;
GRANT EXECUTE ON FUNCTION public.customer_request_trip_refund(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_list_trip_refund_requests(integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_decide_trip_refund(uuid,boolean,text) TO authenticated;
