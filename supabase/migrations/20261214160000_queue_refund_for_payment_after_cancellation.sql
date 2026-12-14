create or replace function public.record_verified_paystack_success(
  p_provider_reference text,
  p_paid_at timestamptz
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_attempt public.trip_payment_attempts%rowtype;
  v_booking public.bookings%rowtype;
  v_refund_id uuid;
  v_refund_created boolean := false;
begin
  if current_setting('request.jwt.claim.role', true) is distinct from 'service_role' then
    raise exception 'Service role required' using errcode = '42501';
  end if;

  if nullif(btrim(p_provider_reference), '') is null or p_paid_at is null then
    raise exception 'A payment reference and verified payment timestamp are required';
  end if;

  -- Read the booking ID first, then lock booking before payment attempt. This
  -- matches the refund-request transaction lock order and avoids lock inversion.
  select * into v_attempt
  from public.trip_payment_attempts
  where provider = 'paystack'
    and provider_reference = p_provider_reference;

  if not found then
    raise exception 'Payment attempt not found';
  end if;

  select * into v_booking
  from public.bookings
  where id = v_attempt.booking_id
  for update;

  if not found or v_booking.customer_id is distinct from v_attempt.payer_id then
    raise exception 'Payment booking ownership could not be confirmed';
  end if;

  select * into v_attempt
  from public.trip_payment_attempts
  where id = v_attempt.id
  for update;

  if not found or v_attempt.provider <> 'paystack'
    or v_attempt.provider_reference is distinct from p_provider_reference then
    raise exception 'Payment attempt changed during reconciliation';
  end if;

  if v_attempt.status in ('pending', 'failed') then
    update public.trip_payment_attempts
    set status = 'succeeded',
        paid_at = p_paid_at,
        failure_code = null,
        updated_at = now()
    where id = v_attempt.id;
    v_attempt.status := 'succeeded';
    v_attempt.paid_at := p_paid_at;
  elsif v_attempt.status not in ('succeeded', 'partially_refunded', 'refunded') then
    raise exception 'Payment attempt is not eligible for successful-payment reconciliation';
  end if;

  -- A payment completed after cancellation must not disappear into a paid
  -- cancelled booking. Queue a refund for MFA-protected administrator review;
  -- never submit a refund automatically.
  if v_booking.status = 'cancelled'
    and v_attempt.status in ('succeeded', 'partially_refunded')
    and v_attempt.amount > v_attempt.amount_refunded then
    insert into public.trip_refund_requests (
      payment_attempt_id,
      booking_id,
      passenger_id,
      amount,
      currency,
      passenger_reason
    )
    values (
      v_attempt.id,
      v_booking.id,
      v_attempt.payer_id,
      v_attempt.amount - v_attempt.amount_refunded,
      'NGN',
      'TIMOVO detected a verified payment after this booking was cancelled. This refund request was created automatically for administrator review.'
    )
    on conflict do nothing
    returning id into v_refund_id;

    if v_refund_id is not null then
      v_refund_created := true;
    else
      select r.id into v_refund_id
      from public.trip_refund_requests r
      where r.payment_attempt_id = v_attempt.id
        and r.status in ('requested', 'approved', 'processing', 'pending', 'needs_attention')
      order by r.created_at desc
      limit 1;
    end if;
  end if;

  return jsonb_build_object(
    'payment_status', v_attempt.status,
    'refund_request_created', v_refund_created,
    'refund_request_id', v_refund_id
  );
end;
$function$;

revoke all on function public.record_verified_paystack_success(text, timestamptz) from public, anon, authenticated;
grant execute on function public.record_verified_paystack_success(text, timestamptz) to service_role;