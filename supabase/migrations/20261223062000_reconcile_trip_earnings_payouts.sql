-- Record ordinary trip-earnings payouts only after Paystack verification.
-- Preserve a separate immutable audit record if a previously successful transfer is reversed.

alter table public.driver_payout_ledger
  drop constraint if exists driver_payout_ledger_provider_status_check;
alter table public.driver_payout_ledger
  add constraint driver_payout_ledger_provider_status_check
  check (provider_status in ('success','reversed'));

create table if not exists public.driver_payout_reversals (
  id uuid primary key default gen_random_uuid(),
  payout_ledger_id uuid not null references public.driver_payout_ledger(id) on delete restrict,
  booking_id uuid not null references public.bookings(id) on delete restrict,
  driver_id uuid not null references public.drivers(id) on delete restrict,
  provider text not null check (provider='paystack'),
  transfer_reference text not null unique,
  amount_kobo bigint not null check (amount_kobo>0),
  currency text not null default 'NGN' check (currency='NGN'),
  verified_at timestamptz not null,
  created_at timestamptz not null default now()
);
alter table public.driver_payout_reversals enable row level security;
revoke all on public.driver_payout_reversals from public,anon,authenticated;
grant select,insert on public.driver_payout_reversals to service_role;

create or replace function public.record_paystack_driver_transfer_event(
  p_reference text,
  p_status text,
  p_transfer_code text,
  p_verified_at timestamptz,
  p_failure_reason text default null
) returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_transfer public.driver_payout_transfers%rowtype;
  v_payment public.trip_payment_attempts%rowtype;
  v_booking public.bookings%rowtype;
  v_ledger public.driver_payout_ledger%rowtype;
begin
  if coalesce(auth.role(),'')<>'service_role' then
    raise exception 'Verified Paystack webhook required' using errcode='42501';
  end if;
  if p_status not in ('pending','otp','success','failed','reversed','rejected') then
    raise exception 'Invalid transfer status';
  end if;
  select * into v_transfer
  from public.driver_payout_transfers
  where reference=p_reference
  for update;
  if not found then raise exception 'Unknown transfer reference'; end if;
  if v_transfer.status in ('success','reversed') and p_status not in ('reversed') then return; end if;
  if p_status in ('success','failed','reversed')
     and (p_verified_at is null or p_verified_at>now()+interval '5 minutes') then
    raise exception 'Verified transfer timestamp required';
  end if;

  update public.driver_payout_transfers
  set status=p_status,
      provider_transfer_code=coalesce(nullif(p_transfer_code,''),provider_transfer_code),
      failure_reason=case when p_status in ('failed','rejected') then left(coalesce(p_failure_reason,'Transfer failed'),500) else null end,
      initiated_at=coalesce(initiated_at,now()),
      verified_at=case when p_status in ('success','failed','reversed','rejected') then coalesce(p_verified_at,now()) else verified_at end,
      updated_at=now()
  where id=v_transfer.id;

  if p_status='success' and v_transfer.purpose='cancellation_compensation' then
    perform public.record_verified_driver_cancellation_compensation(
      v_transfer.compensation_id,'paystack',p_reference,'success',p_verified_at
    );
  elsif p_status='reversed' and v_transfer.purpose='cancellation_compensation' then
    update public.driver_cancellation_compensations
    set decision_status='approved',provider=null,provider_reference=null,provider_status=null,paid_at=null
    where id=v_transfer.compensation_id
      and decision_status='paid'
      and provider_reference=p_reference;
  elsif p_status='success' and v_transfer.purpose='trip_earnings' then
    if v_transfer.booking_id is null
       or v_transfer.payment_attempt_id is null
       or v_transfer.fare_quote_id is null
       or v_transfer.gross_fare is null
       or v_transfer.platform_fee is null
       or v_transfer.driver_net is null
       or v_transfer.commission_rate is null
       or v_transfer.amount_kobo<>round(v_transfer.driver_net*100)::bigint then
      raise exception 'Trip-earnings transfer snapshot is incomplete';
    end if;
    select * into v_booking from public.bookings b
    where b.id=v_transfer.booking_id for update;
    if not found or v_booking.status<>'completed'
       or v_booking.driver_id<>v_transfer.driver_id
       or v_booking.agreed_fare<>v_transfer.gross_fare then
      raise exception 'Completed trip no longer matches the payout snapshot';
    end if;
    select * into v_payment from public.trip_payment_attempts p
    where p.id=v_transfer.payment_attempt_id
      and p.booking_id=v_transfer.booking_id
      and p.payer_id=v_booking.customer_id
      and p.provider='paystack'
      and p.currency='NGN'
    for update;
    if not found or v_payment.status<>'succeeded'
       or v_payment.amount<>v_transfer.gross_fare
       or v_payment.amount_refunded<>0
       or v_payment.paid_at is null
       or nullif(btrim(v_payment.provider_reference),'') is null then
      raise exception 'Passenger payment is no longer eligible for driver payout';
    end if;
    insert into public.driver_payout_ledger(
      booking_id,driver_id,currency,gross_fare,platform_fee,driver_net,
      provider,provider_reference,provider_status,verified_at
    ) values (
      v_transfer.booking_id,v_transfer.driver_id,'NGN',v_transfer.gross_fare,
      v_transfer.platform_fee,v_transfer.driver_net,'paystack',p_reference,'success',p_verified_at
    ) returning * into v_ledger;
  elsif p_status='reversed' and v_transfer.purpose='trip_earnings' then
    update public.driver_payout_ledger
    set provider_status='reversed'
    where booking_id=v_transfer.booking_id
      and driver_id=v_transfer.driver_id
      and provider_reference=p_reference
      and provider_status='success'
    returning * into v_ledger;
    if not found then
      raise exception 'No successful matching trip-earnings payout exists to reverse';
    end if;
    insert into public.driver_payout_reversals(
      payout_ledger_id,booking_id,driver_id,provider,transfer_reference,
      amount_kobo,currency,verified_at
    ) values (
      v_ledger.id,v_ledger.booking_id,v_ledger.driver_id,'paystack',p_reference,
      round(v_ledger.driver_net*100)::bigint,'NGN',p_verified_at
    );
  end if;
end;
$function$;

revoke all on function public.record_paystack_driver_transfer_event(text,text,text,timestamptz,text) from public,anon,authenticated;
grant execute on function public.record_paystack_driver_transfer_event(text,text,text,timestamptz,text) to service_role;
