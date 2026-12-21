-- Rename the timestamp to reflect what it actually represents: when TIMOVO
-- began a complete provider-history observation, not the updatedAt of one refund.
alter table private.paystack_refund_reconciliation_snapshots
  rename column provider_updated_at to observed_at;

alter table private.paystack_refund_reconciliation_snapshots
  rename constraint paystack_refund_snapshot_payment_timestamp_unique
  to paystack_refund_snapshot_payment_observation_unique;

comment on column private.paystack_refund_reconciliation_snapshots.observed_at is
  'TIMOVO observation-start timestamp captured before reading the complete Paystack refund history; not an individual refund updatedAt.';

drop function public.reconcile_paystack_refund_totals(text,bigint,text,timestamp with time zone);

create function public.reconcile_paystack_refund_totals(
  p_provider_reference text,
  p_amount_refunded_kobo bigint,
  p_currency text,
  p_observed_at timestamp with time zone
)
returns jsonb
language plpgsql
security definer
set search_path to 'pg_catalog', 'public'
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
    or p_observed_at is null then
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
    and p_observed_at < v_attempt.refunds_synced_at then
    return jsonb_build_object(
      'applied',false,
      'stale',true,
      'status',v_attempt.status,
      'amount_refunded',v_attempt.amount_refunded
    );
  end if;

  if v_attempt.refunds_synced_at = p_observed_at
    and round(v_attempt.amount_refunded * 100)::bigint <> p_amount_refunded_kobo then
    raise exception 'Conflicting refund totals share the same observation timestamp';
  end if;

  v_new_status := case
    when p_amount_refunded_kobo = v_amount_kobo then 'refunded'
    when p_amount_refunded_kobo > 0 then 'partially_refunded'
    else 'succeeded'
  end;

  insert into private.paystack_refund_reconciliation_snapshots (
    payment_attempt_id, provider_reference, cumulative_refunded_kobo,
    currency, observed_at
  )
  values (
    v_attempt.id, p_provider_reference, p_amount_refunded_kobo,
    p_currency, p_observed_at
  )
  on conflict (payment_attempt_id, observed_at) do nothing;

  update public.trip_payment_attempts
  set amount_refunded = p_amount_refunded_kobo / 100.0,
      status = v_new_status,
      refunded_at = case
        when v_new_status = 'refunded' then coalesce(refunded_at, now())
        else null
      end,
      refunds_synced_at = p_observed_at,
      updated_at = now()
  where id = v_attempt.id;

  return jsonb_build_object(
    'applied',true,'stale',false,
    'status',v_new_status,
    'amount_refunded',p_amount_refunded_kobo / 100.0
  );
end;
$function$;

revoke all on function public.reconcile_paystack_refund_totals(text,bigint,text,timestamp with time zone)
  from public, anon, authenticated;
grant execute on function public.reconcile_paystack_refund_totals(text,bigint,text,timestamp with time zone)
  to service_role;
