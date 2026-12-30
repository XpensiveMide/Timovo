-- Forward-only correction: an approved refund with any persisted Paystack
-- refund identity is an earlier/ambiguous attempt, not a new submission.
-- Preserve the established booking -> payment -> refund lock order.
CREATE OR REPLACE FUNCTION public.admin_claim_trip_refund_submission(p_request_id uuid)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $function$
DECLARE
 v_initial public.trip_refund_requests%rowtype;
 v_request public.trip_refund_requests%rowtype;
 v_booking public.bookings%rowtype;
 v_payment public.trip_payment_attempts%rowtype;
 v_reference text;
 v_action text;
 v_rows integer;
BEGIN
 IF NOT private.timovo_session_is_active() THEN
  RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING errcode='42501';
 END IF;
 IF auth.uid() IS NULL
   OR NOT EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=auth.uid())
   OR coalesce(auth.jwt()->>'aal','aal1')<>'aal2' THEN
  RAISE EXCEPTION 'Administrator MFA required' USING errcode='42501';
 END IF;

 SELECT * INTO v_initial FROM public.trip_refund_requests WHERE id=p_request_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'Refund request not found'; END IF;

 SELECT * INTO v_booking FROM public.bookings WHERE id=v_initial.booking_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Refund booking no longer exists'; END IF;

 SELECT * INTO v_payment FROM public.trip_payment_attempts
 WHERE id=v_initial.payment_attempt_id
   AND booking_id=v_initial.booking_id
   AND payer_id=v_initial.passenger_id
   AND provider='paystack'
 FOR UPDATE;
 IF NOT FOUND OR v_payment.status NOT IN ('succeeded','partially_refunded','refunded')
   OR v_payment.currency<>'NGN'
   OR nullif(btrim(v_payment.provider_reference),'') IS NULL THEN
  RAISE EXCEPTION 'Payment is not eligible for Paystack refund reconciliation';
 END IF;

 SELECT * INTO v_request FROM public.trip_refund_requests
 WHERE id=p_request_id FOR UPDATE;
 IF NOT FOUND
   OR v_request.booking_id IS DISTINCT FROM v_initial.booking_id
   OR v_request.payment_attempt_id IS DISTINCT FROM v_initial.payment_attempt_id
   OR v_request.passenger_id IS DISTINCT FROM v_initial.passenger_id
   OR v_request.currency<>'NGN'
   OR v_request.amount<=0 THEN
  RAISE EXCEPTION 'Refund request identity or amount is invalid';
 END IF;

 v_reference := coalesce(
   nullif(btrim(v_request.provider_refund_reference),''),
   'TIMOVO_REFUND_'||replace(v_request.id::text,'-','')
 );

 IF v_request.status='approved' THEN
  -- Any stored provider ID, reference, or status means a prior attempt may
  -- already exist. Move it to reconciliation only; never issue another POST.
  IF v_request.provider_refund_id IS NOT NULL
     OR v_request.provider_refund_reference IS NOT NULL
     OR v_request.provider_status IS NOT NULL THEN
   UPDATE public.trip_refund_requests
   SET status='processing', provider_refund_reference=v_reference, updated_at=now()
   WHERE id=p_request_id AND status='approved';
   GET DIAGNOSTICS v_rows = ROW_COUNT;
   IF v_rows<>1 THEN RAISE EXCEPTION 'Refund claim was already taken'; END IF;
   v_request.status := 'processing';
   v_request.provider_refund_reference := v_reference;
   v_action := 'reconcile';
  ELSE
   IF v_payment.status='refunded' THEN
    RAISE EXCEPTION 'Payment is already fully refunded';
   END IF;
   IF v_request.amount > v_payment.amount-v_payment.amount_refunded THEN
    RAISE EXCEPTION 'Refund exceeds remaining paid amount';
   END IF;
   UPDATE public.trip_refund_requests SET status='processing',
    provider_refund_reference=v_reference,updated_at=now()
   WHERE id=p_request_id AND status='approved'
     AND provider_refund_id IS NULL
     AND provider_refund_reference IS NULL
     AND provider_status IS NULL;
   GET DIAGNOSTICS v_rows = ROW_COUNT;
   IF v_rows<>1 THEN RAISE EXCEPTION 'Refund claim was already taken'; END IF;
   v_request.status := 'processing';
   v_request.provider_refund_reference := v_reference;
   v_action := 'submit';
  END IF;
 ELSIF v_request.status IN ('processing','pending','needs_attention','processed') THEN
  IF v_request.provider_refund_reference IS NULL THEN
   UPDATE public.trip_refund_requests SET provider_refund_reference=v_reference,updated_at=now()
   WHERE id=p_request_id;
   v_request.provider_refund_reference := v_reference;
  END IF;
  -- Existing/ambiguous provider attempts are lookup-only. Never POST again.
  v_action := 'reconcile';
 ELSE
  RAISE EXCEPTION 'Refund is not approved or awaiting reconciliation';
 END IF;

 RETURN jsonb_build_object(
  'action',v_action,
  'request_status',v_request.status,
  'request_id',v_request.id,
  'payment_reference',v_payment.provider_reference,
  'amount_kobo',round(v_request.amount*100)::bigint,
  'currency',v_payment.currency,
  'refund_reference',v_reference,
  'reason',v_request.passenger_reason
 );
END;
$function$;
REVOKE ALL ON FUNCTION public.admin_claim_trip_refund_submission(uuid) FROM public,anon;
GRANT EXECUTE ON FUNCTION public.admin_claim_trip_refund_submission(uuid) TO authenticated;
