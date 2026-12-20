begin;

create or replace function public.admin_claim_trip_refund_submission(p_request_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request public.trip_refund_requests%rowtype;
  v_payment public.trip_payment_attempts%rowtype;
  v_refund_reference text;
  v_updated integer;
begin
  if auth.uid() is null
    or not exists (select 1 from public.admin_users a where a.user_id = auth.uid())
    or coalesce(auth.jwt()->>'aal', 'aal1') <> 'aal2'
  then
    raise exception 'Administrator MFA required' using errcode = '42501';
  end if;

  select * into v_request
  from public.trip_refund_requests
  where id = p_request_id
  for update;

  if not found then
    raise exception 'Refund request not found';
  end if;

  v_refund_reference := coalesce(
    v_request.provider_refund_reference,
    'TIMOVO_REFUND_' || replace(v_request.id::text, '-', '')
  );

  -- Existing in-flight/ambiguous requests are recovery-only, including rows
  -- created by the older claim function before it persisted the reference.
  -- Never grant a second Paystack POST after a request left approved status.
  if v_request.status in ('processing', 'needs_attention')
    or (v_request.status <> 'approved' and v_request.provider_refund_reference is not null) then
    select * into v_payment
    from public.trip_payment_attempts
    where id = v_request.payment_attempt_id
    for update;

    if not found or v_payment.provider <> 'paystack'
      or nullif(v_payment.provider_reference, '') is null then
      raise exception 'Payment attempt cannot be reconciled';
    end if;

    if v_request.provider_refund_reference is null then
      update public.trip_refund_requests
      set provider_refund_reference = v_refund_reference,
          updated_at = now()
      where id = v_request.id
        and status in ('processing', 'needs_attention')
        and provider_refund_reference is null;
    end if;

    return jsonb_build_object(
      'request_id', v_request.id,
      'payment_reference', v_payment.provider_reference,
      'payment_amount_kobo', round(v_payment.amount * 100)::bigint,
      'amount_kobo', round(v_request.amount * 100)::bigint,
      'currency', v_payment.currency,
      'refund_reference', v_refund_reference,
      'reason', v_request.passenger_reason,
      'submission_allowed', false,
      'reconciliation_only', true
    );
  end if;

  if v_request.status <> 'approved' then
    raise exception 'Refund is not approved for first submission';
  end if;

  select * into v_payment
  from public.trip_payment_attempts
  where id = v_request.payment_attempt_id
  for update;

  if not found
    or v_payment.provider <> 'paystack'
    or v_payment.status not in ('succeeded', 'partially_refunded')
    or v_payment.currency <> 'NGN'
    or nullif(v_payment.provider_reference, '') is null
  then
    raise exception 'Payment is not refundable';
  end if;

  if v_request.amount <= 0
    or v_request.amount > v_payment.amount - v_payment.amount_refunded
  then
    raise exception 'Refund exceeds remaining paid amount';
  end if;

  if v_request.currency <> 'NGN' then
    raise exception 'Refund currency is not supported';
  end if;

  update public.trip_refund_requests
  set status = 'processing',
      provider_refund_reference = v_refund_reference,
      provider_status = 'submission_claimed',
      updated_at = now()
  where id = p_request_id
    and status = 'approved'
    and provider_refund_reference is null;

  get diagnostics v_updated = row_count;
  if v_updated <> 1 then
    raise exception 'Refund submission was already claimed; reconcile the existing reference';
  end if;

  return jsonb_build_object(
    'request_id', v_request.id,
    'payment_reference', v_payment.provider_reference,
    'payment_amount_kobo', round(v_payment.amount * 100)::bigint,
    'amount_kobo', round(v_request.amount * 100)::bigint,
    'currency', v_payment.currency,
    'refund_reference', v_refund_reference,
    'reason', v_request.passenger_reason,
    'submission_allowed', true,
    'reconciliation_only', false
  );
end;
$$;

revoke all on function public.admin_claim_trip_refund_submission(uuid)
  from public, anon, service_role;
grant execute on function public.admin_claim_trip_refund_submission(uuid)
  to authenticated;

commit;
