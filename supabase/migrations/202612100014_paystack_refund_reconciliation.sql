-- Reconcile Paystack refunds from the provider's complete refund list.
-- Branch-only: review and test on a non-production Supabase branch before applying anywhere.
-- Aggregate snapshots are versioned by the provider's latest refund updated_at timestamp.
begin;

alter table public.trip_payment_attempts
  add column if not exists refunds_synced_at timestamptz;

comment on column public.trip_payment_attempts.refunds_synced_at is
  'Latest Paystack refund updated_at timestamp included in the authoritative refund aggregate.';

create or replace function public.reconcile_paystack_refund_totals(
  p_provider_reference text,
  p_amount_refunded_kobo bigint,
  p_currency text,
  p_provider_updated_at timestamptz
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, public
as $function$
declare
  v_attempt public.trip_payment_attempts%rowtype;
  v_amount_kobo bigint;
  v_new_status text;
begin
  if current_setting('request.jwt.claim.role', true) is distinct from 'service_role' then
    raise exception 'Service role required';
  end if;

  if nullif(btrim(p_provider_reference), '') is null
    or p_amount_refunded_kobo is null
    or p_amount_refunded_kobo < 0
    or p_currency is distinct from 'NGN'
    or p_provider_updated_at is null then
    raise exception 'Invalid Paystack refund aggregate';
  end if;

  select * into v_attempt
  from public.trip_payment_attempts
  where provider = 'paystack'
    and provider_reference = p_provider_reference
  for update;

  if not found then
    raise exception 'Payment attempt not found';
  end if;

  v_amount_kobo := round(v_attempt.amount * 100)::bigint;
  if p_amount_refunded_kobo > v_amount_kobo then
    raise exception 'Refund aggregate exceeds original payment amount';
  end if;

  if v_attempt.status not in ('succeeded','partially_refunded','refunded') then
    raise exception 'Payment is not in a refundable recorded state';
  end if;

  if v_attempt.refunds_synced_at is not null
    and p_provider_updated_at < v_attempt.refunds_synced_at then
    return jsonb_build_object(
      'applied',false,
      'stale',true,
      'status',v_attempt.status,
      'amount_refunded',v_attempt.amount_refunded
    );
  end if;

  if v_attempt.refunds_synced_at = p_provider_updated_at
    and round(v_attempt.amount_refunded * 100)::bigint <> p_amount_refunded_kobo then
    raise exception 'Conflicting refund totals share the same provider update timestamp';
  end if;

  v_new_status := case
    when p_amount_refunded_kobo = v_amount_kobo then 'refunded'
    when p_amount_refunded_kobo > 0 then 'partially_refunded'
    else 'succeeded'
  end;

  update public.trip_payment_attempts
  set amount_refunded = p_amount_refunded_kobo / 100.0,
      status = v_new_status,
      refunded_at = case
        when v_new_status = 'refunded' then coalesce(refunded_at, now())
        else null
      end,
      refunds_synced_at = p_provider_updated_at,
      updated_at = now()
  where id = v_attempt.id;

  return jsonb_build_object(
    'applied',true,
    'stale',false,
    'status',v_new_status,
    'amount_refunded',p_amount_refunded_kobo / 100.0
  );
end;
$function$;

revoke all on function public.reconcile_paystack_refund_totals(text,bigint,text,timestamptz) from public, anon, authenticated;
grant execute on function public.reconcile_paystack_refund_totals(text,bigint,text,timestamptz) to service_role;

commit;
