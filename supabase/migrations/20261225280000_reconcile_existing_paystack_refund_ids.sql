-- A pre-existing Paystack refund ID is evidence that submission may already have
-- reached the provider. Even if the local request still says approved, reconcile
-- by the stable reference; never issue another POST.
create or replace function public.admin_claim_trip_refund_submission(p_request_id uuid)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare
  v_request public.trip_refund_requests%rowtype;
  v_payment public.trip_payment_attempts%rowtype;
  v_reference text;
  v_action text;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501';
  end if;
  if auth.uid() is null
    or not exists(select 1 from public.admin_users a where a.user_id=auth.uid())
    or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then
    raise exception 'Administrator MFA required' using errcode='42501';
  end if;

  select * into v_request
  from public.trip_refund_requests
  where id=p_request_id
  for update;
  if not found then raise exception 'Refund request not found'; end if;

  select * into v_payment
  from public.trip_payment_attempts
  where id=v_request.payment_attempt_id
  for update;
  if not found or v_payment.provider<>'paystack'
    or v_payment.status not in ('succeeded','partially_refunded','refunded') then
    raise exception 'Payment is not eligible for Paystack refund reconciliation';
  end if;

  v_reference := coalesce(nullif(v_request.provider_refund_reference,''),
    'TIMOVO_REFUND_'||replace(v_request.id::text,'-',''));

  if v_request.status='approved' and v_request.provider_refund_id is not null then
    -- The provider has already assigned an ID. Move into lookup-only recovery.
    update public.trip_refund_requests
    set status='processing',
        provider_refund_reference=v_reference,
        provider_status=coalesce(provider_status,'provider_refund_id_present'),
        updated_at=now()
    where id=p_request_id and status='approved' and provider_refund_id is not null;
    if not found then raise exception 'Refund reconciliation claim changed; retry lookup'; end if;
    v_request.status := 'processing';
    v_action := 'reconcile';
  elsif v_request.status='approved' then
    if v_payment.status='refunded' then
      raise exception 'Payment is already fully refunded';
    end if;
    if v_request.amount > v_payment.amount-v_payment.amount_refunded then
      raise exception 'Refund exceeds remaining paid amount';
    end if;
    update public.trip_refund_requests
    set status='processing',provider_refund_reference=v_reference,updated_at=now()
    where id=p_request_id and status='approved' and provider_refund_id is null;
    if not found then raise exception 'Refund claim was already taken'; end if;
    v_request.status := 'processing';
    v_action := 'submit';
  elsif v_request.status in ('processing','needs_attention','processed') then
    if v_request.provider_refund_reference is null then
      update public.trip_refund_requests
      set provider_refund_reference=v_reference,updated_at=now()
      where id=p_request_id and status=v_request.status;
      if not found then raise exception 'Refund reconciliation claim changed; retry lookup'; end if;
    end if;
    v_action := 'reconcile';
  else
    raise exception 'Refund is not approved or awaiting reconciliation';
  end if;

  return jsonb_build_object(
    'action',v_action,
    'request_id',v_request.id,
    'request_status',v_request.status,
    'payment_reference',v_payment.provider_reference,
    'amount_kobo',round(v_request.amount*100)::bigint,
    'currency',v_payment.currency,
    'refund_reference',v_reference,
    'reason',v_request.passenger_reason
  );
end
$$;

revoke all on function public.admin_claim_trip_refund_submission(uuid) from public,anon;
grant execute on function public.admin_claim_trip_refund_submission(uuid) to authenticated;
