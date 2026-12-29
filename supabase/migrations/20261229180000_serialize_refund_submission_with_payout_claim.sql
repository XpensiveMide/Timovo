-- Keep refund submission and payout claim on one lock order:
-- booking -> payment attempt -> refund request. The payout claim already uses
-- this order; taking refund first here can deadlock against a payout claim.
CREATE OR REPLACE FUNCTION public.admin_claim_trip_refund_submission(p_request_id uuid)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $function$
DECLARE
 v_initial public.trip_refund_requests%rowtype;
 v_request public.trip_refund_requests%rowtype;
 v_booking public.bookings%rowtype;
 v_payment public.trip_payment_attempts%rowtype;
BEGIN
 IF NOT private.timovo_session_is_active() THEN
  RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING errcode='42501';
 END IF;
 IF auth.uid() IS NULL
   OR NOT EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=auth.uid())
   OR coalesce(auth.jwt()->>'aal','aal1')<>'aal2' THEN
  RAISE EXCEPTION 'Administrator MFA required' USING errcode='42501';
 END IF;

 -- Initial read only discovers the parent rows; it deliberately takes no lock.
 SELECT * INTO v_initial FROM public.trip_refund_requests
 WHERE id=p_request_id;
 IF NOT FOUND THEN
  RAISE EXCEPTION 'Refund request not found';
 END IF;

 SELECT * INTO v_booking FROM public.bookings
 WHERE id=v_initial.booking_id FOR UPDATE;
 IF NOT FOUND THEN
  RAISE EXCEPTION 'Refund booking no longer exists';
 END IF;

 SELECT * INTO v_payment FROM public.trip_payment_attempts
 WHERE id=v_initial.payment_attempt_id
   AND booking_id=v_initial.booking_id
   AND payer_id=v_initial.passenger_id
   AND provider='paystack'
 FOR UPDATE;
 IF NOT FOUND OR v_payment.status NOT IN ('succeeded','partially_refunded') THEN
  RAISE EXCEPTION 'Payment is not refundable';
 END IF;

 -- Re-read and lock the request last, matching payout claim lock ordering.
 SELECT * INTO v_request FROM public.trip_refund_requests
 WHERE id=p_request_id FOR UPDATE;
 IF NOT FOUND
   OR v_request.booking_id IS DISTINCT FROM v_initial.booking_id
   OR v_request.payment_attempt_id IS DISTINCT FROM v_initial.payment_attempt_id
   OR v_request.passenger_id IS DISTINCT FROM v_initial.passenger_id
   OR v_request.status NOT IN ('approved','processing','pending','needs_attention','processed') THEN
  RAISE EXCEPTION 'Refund is not approved for submission';
 END IF;
 IF v_request.currency<>'NGN' OR v_payment.currency<>'NGN'
   OR nullif(btrim(v_payment.provider_reference),'') IS NULL
   OR v_request.amount<=0 THEN
  RAISE EXCEPTION 'Refund payment identity or amount is incomplete';
 END IF;
 IF v_request.status='approved'
   AND v_request.amount > v_payment.amount-v_payment.amount_refunded THEN
  RAISE EXCEPTION 'Refund exceeds remaining paid amount';
 END IF;

 IF v_request.status='approved' THEN
  UPDATE public.trip_refund_requests
  SET status='processing',updated_at=now()
  WHERE id=p_request_id AND status='approved';
 END IF;

 RETURN jsonb_build_object(
  'action',CASE WHEN v_request.status='approved' THEN 'submit' ELSE 'reconcile' END,
  'request_status',v_request.status,
  'request_id',v_request.id,
  'payment_reference',v_payment.provider_reference,
  'amount_kobo',round(v_request.amount*100)::bigint,
  'currency','NGN',
  'refund_reference','TIMOVO_REFUND_'||replace(v_request.id::text,'-',''),
  'reason',v_request.passenger_reason
 );
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_claim_trip_refund_submission(uuid) FROM public,anon;
GRANT EXECUTE ON FUNCTION public.admin_claim_trip_refund_submission(uuid) TO authenticated;
