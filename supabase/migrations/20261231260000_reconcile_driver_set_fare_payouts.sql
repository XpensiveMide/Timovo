-- Forward reconciliation: ordinary trip-earnings payout preparation and
-- transfer claim must both match the fare actually submitted by the driver.
-- Legacy counteroffer columns remain for historical compatibility only.

create or replace function public.admin_prepare_trip_earnings_payout(p_booking_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_booking public.bookings%rowtype;
  v_offer public.driver_offers%rowtype;
  v_quote private.fairfare_quotes%rowtype;
  v_payment public.trip_payment_attempts%rowtype;
  v_recipient public.driver_payout_recipients%rowtype;
  v_gross numeric(12,2);
  v_fee numeric(12,2);
  v_net numeric(12,2);
  v_reference text;
  v_transfer_id uuid;
  v_success_count integer;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active' using errcode='42501';
  end if;
  if auth.uid() is null
     or not exists(select 1 from public.admin_users a where a.user_id=auth.uid())
     or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then
    raise exception 'Administrator MFA required' using errcode='42501';
  end if;

  select * into v_booking
  from public.bookings b
  where b.id=p_booking_id
  for update;
  if not found or v_booking.status<>'completed'
     or v_booking.driver_id is null
     or v_booking.agreed_fare is null
     or v_booking.trip_completed_at is null
     or v_booking.currency<>'NGN' then
    raise exception 'Only a completed NGN trip with an assigned driver and agreed fare can be prepared';
  end if;

  if exists(select 1 from public.driver_payout_transfers t
            where t.booking_id=p_booking_id and t.purpose='trip_earnings') then
    raise exception 'A trip-earnings payout has already been prepared for this booking';
  end if;
  if exists(select 1 from public.driver_payout_ledger l where l.booking_id=p_booking_id) then
    raise exception 'A payout ledger entry already exists for this booking';
  end if;

  select * into v_offer
  from public.driver_offers o
  where o.booking_id=v_booking.id
    and o.driver_id=v_booking.driver_id
    and o.vehicle_id=v_booking.vehicle_id
    and o.status='accepted'
    and v_booking.agreed_fare = o.offered_fare
  order by o.created_at desc
  limit 1;
  if not found then
    raise exception 'No accepted driver offer matches the completed trip and agreed fare';
  end if;

  select * into v_quote
  from private.fairfare_quotes q
  where q.booking_id=v_booking.id
    and q.driver_id=v_booking.driver_id
    and q.vehicle_id=v_booking.vehicle_id
    and q.consumed_offer_id=v_offer.id
    and q.consumed_at is not null
    and q.currency='NGN'
  order by q.created_at desc
  limit 1;
  if not found then
    raise exception 'A consumed server-issued FairFare quote matching the accepted offer is required';
  end if;

  select count(*) into v_success_count
  from public.trip_payment_attempts p
  where p.booking_id=v_booking.id
    and p.payer_id=v_booking.customer_id
    and p.provider='paystack'
    and p.currency='NGN'
    and p.status='succeeded';
  if v_success_count<>1 then
    raise exception 'Exactly one successful Paystack passenger payment is required';
  end if;

  select * into v_payment
  from public.trip_payment_attempts p
  where p.booking_id=v_booking.id
    and p.payer_id=v_booking.customer_id
    and p.provider='paystack'
    and p.currency='NGN'
    and p.status='succeeded'
  for update;
  if not found
     or v_payment.amount<>v_booking.agreed_fare
     or v_payment.amount_refunded<>0
     or v_payment.paid_at is null
     or nullif(btrim(v_payment.provider_reference),'') is null then
    raise exception 'Passenger payment must exactly match the agreed fare and have no refunds';
  end if;

  select * into v_recipient
  from public.driver_payout_recipients r
  where r.driver_id=v_booking.driver_id
    and r.provider='paystack'
    and r.currency='NGN'
    and r.status='active';
  if not found then
    raise exception 'The driver must have an active verified Paystack payout recipient';
  end if;

  v_gross := round(v_booking.agreed_fare,2);
  if v_quote.commission_rate<0 or v_quote.commission_rate>0.25 then
    raise exception 'The FairFare commission snapshot is outside the approved range';
  end if;
  v_fee := round(v_gross*v_quote.commission_rate,2);
  v_net := round(v_gross-v_fee,2);
  if v_net<=0 or v_net<v_quote.required_driver_net then
    raise exception 'The reconciled driver net does not meet the FairFare earnings floor';
  end if;

  v_reference := 'TIMO-EARN-' || replace(gen_random_uuid()::text,'-','');
  insert into public.driver_payout_transfers(
    reference,purpose,booking_id,driver_id,amount_kobo,currency,status,provider,
    prepared_by,payment_attempt_id,fare_quote_id,gross_fare,platform_fee,driver_net,commission_rate
  ) values (
    v_reference,'trip_earnings',v_booking.id,v_booking.driver_id,
    round(v_net*100)::bigint,'NGN','prepared','paystack',
    auth.uid(),v_payment.id,v_quote.id,v_gross,v_fee,v_net,v_quote.commission_rate
  ) returning id into v_transfer_id;

  return v_transfer_id;
end;
$function$;

revoke all on function public.admin_prepare_trip_earnings_payout(uuid) from public, anon;
grant execute on function public.admin_prepare_trip_earnings_payout(uuid) to authenticated;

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
      AND v_booking.agreed_fare=o.offered_fare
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


-- Keep the admin candidate read model aligned with preparation and claim:
-- only the fare originally submitted by the driver is eligible. Legacy
-- counteroffer columns remain for historical compatibility, never payout.
CREATE OR REPLACE FUNCTION public.admin_list_trip_earnings_payout_candidates(p_limit integer default 50)
RETURNS TABLE(booking_id uuid,driver_id uuid,agreed_fare numeric,trip_completed_at timestamptz,pickup text,destination text,city text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=''
AS $function$
BEGIN
 IF NOT private.timovo_session_is_active()
    OR auth.uid() IS NULL
    OR NOT EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=auth.uid())
    OR coalesce(auth.jwt()->>'aal','aal1')<>'aal2' THEN
  RAISE EXCEPTION 'Administrator MFA required' USING errcode='42501';
 END IF;
 RETURN QUERY
 SELECT b.id,b.driver_id,b.agreed_fare,b.trip_completed_at,b.pickup,b.destination,b.city
 FROM public.bookings b
 WHERE b.status='completed'
   AND b.trip_completed_at IS NOT NULL
   AND b.driver_id IS NOT NULL
   AND b.vehicle_id IS NOT NULL
   AND b.currency='NGN'
   AND EXISTS(
     SELECT 1 FROM public.driver_offers o
     JOIN private.fairfare_quotes q ON q.consumed_offer_id=o.id
     WHERE o.booking_id=b.id AND o.driver_id=b.driver_id
       AND o.vehicle_id=b.vehicle_id AND o.status='accepted'
       AND b.agreed_fare=o.offered_fare
       AND q.booking_id=b.id AND q.driver_id=b.driver_id
       AND q.vehicle_id=b.vehicle_id AND q.consumed_at IS NOT NULL
       AND q.currency='NGN' AND q.required_driver_net>0
       AND q.commission_rate IS NOT NULL
       AND q.commission_rate BETWEEN 0 AND 0.25
   )
   AND EXISTS(
     SELECT 1 FROM public.trip_payment_attempts p
     WHERE p.booking_id=b.id AND p.payer_id=b.customer_id
       AND p.provider='paystack' AND p.currency='NGN'
       AND p.status='succeeded' AND p.amount=b.agreed_fare
       AND p.amount_refunded=0 AND p.paid_at IS NOT NULL
       AND nullif(btrim(p.provider_reference),'') IS NOT NULL
   )
   AND (
     SELECT count(*) FROM public.trip_payment_attempts p
     WHERE p.booking_id=b.id AND p.payer_id=b.customer_id
       AND p.provider='paystack' AND p.currency='NGN'
       AND p.status='succeeded'
   )=1
   AND EXISTS(
     SELECT 1 FROM public.driver_payout_recipients r
     WHERE r.driver_id=b.driver_id AND r.provider='paystack'
       AND r.currency='NGN' AND r.status='active'
   )
   AND NOT EXISTS(
     SELECT 1 FROM public.driver_payout_transfers t
     WHERE t.booking_id=b.id AND t.purpose='trip_earnings'
   )
   AND NOT EXISTS(
     SELECT 1 FROM public.driver_payout_ledger l WHERE l.booking_id=b.id
   )
 ORDER BY b.trip_completed_at ASC
 LIMIT greatest(1,least(coalesce(p_limit,50),100));
END;
$function$;
REVOKE ALL ON FUNCTION public.admin_list_trip_earnings_payout_candidates(integer) FROM public,anon;
GRANT EXECUTE ON FUNCTION public.admin_list_trip_earnings_payout_candidates(integer) TO authenticated;
