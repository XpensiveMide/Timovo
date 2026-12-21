-- Reconcile cumulative Paystack refunds against previously posted trip earnings.
-- Safe to call repeatedly: the cumulative refunded amount is the idempotency boundary.
create table if not exists public.timovo_platform_revenue_adjustments (
 id uuid primary key default gen_random_uuid(),
 booking_id uuid not null references public.bookings(id) on delete restrict,
 payment_reference text not null,
 amount numeric(14,2) not null check (amount < 0),
 currency text not null default 'NGN' check (currency='NGN'),
 idempotency_key text not null unique,
 description text not null default '',
 created_at timestamptz not null default now()
);
alter table public.timovo_platform_revenue_adjustments enable row level security;
revoke all on public.timovo_platform_revenue_adjustments from public,anon,authenticated;
comment on table public.timovo_platform_revenue_adjustments is
 'Private negative platform revenue adjustments for verified payment refunds.';

create or replace function public.timovo_reconcile_trip_refund(p_payment_reference text)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare
 v_payment public.trip_payment_attempts%rowtype;
 v_booking public.bookings%rowtype;
 v_driver_earning public.timovo_driver_earnings_ledger%rowtype;
 v_platform_fee public.timovo_platform_revenue_ledger%rowtype;
 v_refund_cents bigint;
 v_total_cents bigint;
 v_driver_target numeric(14,2);
 v_platform_target numeric(14,2);
 v_driver_reversed numeric(14,2);
 v_platform_reversed numeric(14,2);
 v_driver_delta numeric(14,2);
 v_platform_delta numeric(14,2);
 v_key text;
begin
 if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then
  raise exception 'Service role required' using errcode='42501';
 end if;
 if nullif(btrim(p_payment_reference),'') is null then raise exception 'Payment reference required'; end if;
 select * into v_payment from public.trip_payment_attempts
 where provider='paystack' and provider_reference=p_payment_reference for update;
 if not found then raise exception 'Paystack payment not found'; end if;
 if v_payment.status not in ('partially_refunded','refunded') or v_payment.amount_refunded <= 0 then
  raise exception 'Payment does not have a verified refund'; end if;
 select * into v_booking from public.bookings where id=v_payment.booking_id for update;
 if not found then raise exception 'Booking not found'; end if;
 select * into v_driver_earning from public.timovo_driver_earnings_ledger
 where booking_id=v_booking.id and entry_type='trip_earning';
 if not found then
  return jsonb_build_object('reconciled',false,'reason','No driver earning was posted for this booking');
 end if;
 select * into v_platform_fee from public.timovo_platform_revenue_ledger
 where booking_id=v_booking.id;
 if not found then raise exception 'Platform fee ledger entry missing; manual review required'; end if;
 v_refund_cents:=round(v_payment.amount_refunded*100)::bigint;
 v_total_cents:=round(v_payment.amount*100)::bigint;
 if v_refund_cents<=0 or v_refund_cents>v_total_cents or v_total_cents<=0 then
  raise exception 'Refund amount is outside the original payment amount';
 end if;
 v_driver_target:=round(v_driver_earning.amount*v_refund_cents/v_total_cents,2);
 v_platform_target:=round(v_platform_fee.amount*v_refund_cents/v_total_cents,2);
 select coalesce(sum(abs(amount)),0) into v_driver_reversed
 from public.timovo_driver_earnings_ledger
 where booking_id=v_booking.id and entry_type='refund_reversal';
 select coalesce(sum(abs(amount)),0) into v_platform_reversed
 from public.timovo_platform_revenue_adjustments where booking_id=v_booking.id;
 v_driver_delta:=round(v_driver_target-v_driver_reversed,2);
 v_platform_delta:=round(v_platform_target-v_platform_reversed,2);
 v_key:='refund:'||v_payment.id::text||':'||v_refund_cents::text;
 if v_driver_delta < 0 or v_platform_delta < 0 then
  raise exception 'Refund reconciliation moved backwards; manual review required';
 end if;
 if v_driver_delta>0 then
  insert into public.timovo_driver_earnings_ledger
   (driver_id,booking_id,entry_type,amount,currency,idempotency_key,description)
  values(v_driver_earning.driver_id,v_booking.id,'refund_reversal',-v_driver_delta,'NGN',
   v_key||':driver','Proportional driver earnings reversal for verified Paystack refund')
  on conflict(idempotency_key) do nothing;
 end if;
 if v_platform_delta>0 then
  insert into public.timovo_platform_revenue_adjustments
   (booking_id,payment_reference,amount,currency,idempotency_key,description)
  values(v_booking.id,p_payment_reference,-v_platform_delta,'NGN',
   v_key||':platform','Proportional platform fee reversal for verified Paystack refund')
  on conflict(idempotency_key) do nothing;
 end if;
 return jsonb_build_object('reconciled',true,'driver_reversal',v_driver_delta,
  'platform_fee_reversal',v_platform_delta,'cumulative_refund',v_payment.amount_refunded,
  'currency','NGN');
end;
$$;
revoke all on function public.timovo_reconcile_trip_refund(text) from public,anon,authenticated;
grant execute on function public.timovo_reconcile_trip_refund(text) to service_role;