-- Revalidate payout eligibility inside the same database transaction that
-- claims a prepared transfer. Edge-function preflight alone leaves a race
-- between checking trip/payment state and marking the transfer initiating.
CREATE OR REPLACE FUNCTION public.admin_claim_driver_payout_transfer(p_transfer_id uuid)
RETURNS TABLE(transfer_reference text,amount_kobo bigint,driver_id uuid,purpose text,compensation_id uuid)
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $function$
DECLARE
  v public.driver_payout_transfers%rowtype;
  v_recipient public.driver_payout_recipients%rowtype;
  v_booking public.bookings%rowtype;
  v_payment public.trip_payment_attempts%rowtype;
  v_quote private.fairfare_quotes%rowtype;
  v_offer public.driver_offers%rowtype;
  v_comp public.driver_cancellation_compensations%rowtype;
  v_success_count integer;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active' USING errcode='42501';
  END IF;
  IF auth.uid() IS NULL
     OR NOT EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=auth.uid())
     OR coalesce(auth.jwt()->>'aal','aal1')<>'aal2' THEN
    RAISE EXCEPTION 'Administrator MFA required' USING errcode='42501';
  END IF;

  SELECT * INTO v
  FROM public.driver_payout_transfers
  WHERE id=p_transfer_id AND status='prepared'
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Transfer is not in prepared state; do not create a second transfer';
  END IF;

  SELECT * INTO v_recipient
  FROM public.driver_payout_recipients r
  WHERE r.driver_id=v.driver_id
    AND r.provider='paystack'
    AND r.currency='NGN'
    AND r.status='active'
  FOR UPDATE;
  IF NOT FOUND OR nullif(btrim(v_recipient.recipient_code),'') IS NULL THEN
    RAISE EXCEPTION 'An active verified NGN Paystack payout recipient is required';
  END IF;

  IF v.purpose='trip_earnings' THEN
    SELECT * INTO v_booking
    FROM public.bookings b
    WHERE b.id=v.booking_id
    FOR UPDATE;
    IF NOT FOUND OR v_booking.status<>'completed'
       OR v_booking.driver_id<>v.driver_id
       OR v_booking.agreed_fare<>v.gross_fare
       OR v_booking.currency<>'NGN'
       OR v_booking.trip_completed_at IS NULL
       OR v_booking.vehicle_id IS NULL
       OR v.currency<>'NGN'
       OR v.provider<>'paystack'
       OR v.payment_attempt_id IS NULL
       OR v.fare_quote_id IS NULL THEN
      RAISE EXCEPTION 'Completed trip no longer matches the prepared payout snapshot';
    END IF;

    -- Lock every existing payment attempt for this booking before counting
    -- successful charges, so a concurrent status change cannot slip past the check.
    PERFORM 1
    FROM public.trip_payment_attempts p
    WHERE p.booking_id=v.booking_id
      AND p.payer_id=v_booking.customer_id
      AND p.provider='paystack'
      AND p.currency='NGN'
    FOR UPDATE;

    SELECT count(*) INTO v_success_count
    FROM public.trip_payment_attempts p
    WHERE p.booking_id=v.booking_id
      AND p.payer_id=v_booking.customer_id
      AND p.provider='paystack'
      AND p.currency='NGN'
      AND p.status='succeeded';
    IF v_success_count<>1 THEN
      RAISE EXCEPTION 'Exactly one successful Paystack passenger payment is required at transfer claim';
    END IF;

    SELECT * INTO v_payment
    FROM public.trip_payment_attempts p
    WHERE p.id=v.payment_attempt_id
      AND p.booking_id=v.booking_id
      AND p.payer_id=v_booking.customer_id
      AND p.provider='paystack'
      AND p.currency='NGN'
    FOR UPDATE;
    IF NOT FOUND OR v_payment.status<>'succeeded'
       OR v_payment.amount<>v.gross_fare
       OR v_payment.amount_refunded<>0
       OR v_payment.paid_at IS NULL
       OR nullif(btrim(v_payment.provider_reference),'') IS NULL THEN
      RAISE EXCEPTION 'Passenger payment is no longer fully paid and eligible for payout';
    END IF;

    -- A refund request may be in-flight before Paystack's cumulative refund
    -- webhook updates the payment row. Do not pay the driver during that window.
    PERFORM 1 FROM public.trip_refund_requests r
    WHERE r.payment_attempt_id=v.payment_attempt_id
    FOR UPDATE;
    IF EXISTS (
      SELECT 1 FROM public.trip_refund_requests r
      WHERE r.payment_attempt_id=v.payment_attempt_id
        AND r.status IN ('requested','approved','processing','pending','needs_attention','processed')
    ) THEN
      RAISE EXCEPTION 'Passenger refund is open or awaiting provider reconciliation';
    END IF;

    SELECT * INTO v_offer
    FROM public.driver_offers o
    WHERE o.booking_id=v.booking_id
      AND o.driver_id=v.driver_id
      AND o.vehicle_id=v_booking.vehicle_id
      AND o.status='accepted'
      AND v_booking.agreed_fare IN (o.offered_fare,o.passenger_counter_fare,o.driver_counter_fare)
    ORDER BY o.created_at DESC
    LIMIT 1
    FOR SHARE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Accepted driver offer no longer matches the completed trip';
    END IF;

    SELECT * INTO v_quote
    FROM private.fairfare_quotes q
    WHERE q.id=v.fare_quote_id
      AND q.booking_id=v.booking_id
      AND q.driver_id=v.driver_id
      AND q.vehicle_id=v_booking.vehicle_id
      AND q.consumed_offer_id=v_offer.id
      AND q.consumed_at IS NOT NULL
      AND q.currency='NGN'
    FOR SHARE;
    IF NOT FOUND
       OR v_quote.commission_rate IS NULL
       OR v_quote.required_driver_net IS NULL
       OR v_quote.commission_rate NOT BETWEEN 0 AND 0.25
       OR v.commission_rate IS DISTINCT FROM v_quote.commission_rate
       OR v.platform_fee<>round(v.gross_fare*v_quote.commission_rate,2)
       OR v.gross_fare<>v.platform_fee+v.driver_net
       OR v.driver_net< v_quote.required_driver_net
       OR v.amount_kobo<>round(v.driver_net*100)::bigint THEN
      RAISE EXCEPTION 'FairFare quote and payout amounts no longer match';
    END IF;

  ELSIF v.purpose='cancellation_compensation' THEN
    IF v.compensation_id IS NULL OR v.currency<>'NGN' OR v.provider<>'paystack' THEN
      RAISE EXCEPTION 'Cancellation compensation transfer snapshot is incomplete';
    END IF;
    SELECT * INTO v_comp
    FROM public.driver_cancellation_compensations c
    WHERE c.id=v.compensation_id
    FOR UPDATE;
    IF NOT FOUND OR v_comp.decision_status<>'approved'
       OR v_comp.driver_id<>v.driver_id
       OR v_comp.currency<>'NGN'
       OR round(v_comp.amount*100)::bigint<>v.amount_kobo
       OR v_comp.provider_reference IS NOT NULL THEN
      RAISE EXCEPTION 'Approved unpaid compensation and transfer amount must still match';
    END IF;
  ELSE
    RAISE EXCEPTION 'Unsupported driver transfer purpose';
  END IF;

  UPDATE public.driver_payout_transfers
  SET status='initiating',
      initiated_at=now(),
      recipient_code_snapshot=v_recipient.recipient_code,
      updated_at=now()
  WHERE id=v.id
  RETURNING * INTO v;

  RETURN QUERY SELECT v.reference,v.amount_kobo,v.driver_id,v.purpose,v.compensation_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.admin_claim_driver_payout_transfer(uuid) FROM public,anon;
GRANT EXECUTE ON FUNCTION public.admin_claim_driver_payout_transfer(uuid) TO authenticated;
