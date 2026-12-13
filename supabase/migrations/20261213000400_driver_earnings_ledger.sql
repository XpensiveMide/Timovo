-- TIMOVO driver earnings ledger.
-- Accrual-only foundation: no payout initiation, bank details or transfer controls.
-- The 10% commission is a development model and requires owner/legal approval before launch.

begin;

create table if not exists public.driver_earnings_ledger (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null unique references public.bookings(id) on delete restrict,
  payment_attempt_id uuid not null unique references public.trip_payment_attempts(id) on delete restrict,
  driver_id uuid not null references auth.users(id) on delete restrict,
  currency text not null default 'NGN' check (currency = 'NGN'),
  gross_amount numeric(12,2) not null check (gross_amount >= 0),
  refunded_amount numeric(12,2) not null default 0 check (refunded_amount >= 0),
  commission_rate numeric(5,4) not null check (commission_rate >= 0 and commission_rate <= 0.5),
  commission_amount numeric(12,2) not null check (commission_amount >= 0),
  driver_net_amount numeric(12,2) not null check (driver_net_amount >= 0),
  status text not null check (status in ('pending','available','paid','reversed','recovery_required')),
  completed_at timestamptz not null,
  available_at timestamptz not null,
  paid_at timestamptz,
  payout_reference text,
  created_at timestamptz not null default pg_catalog.now(),
  updated_at timestamptz not null default pg_catalog.now()
);

create index if not exists driver_earnings_ledger_driver_completed_idx
  on public.driver_earnings_ledger(driver_id, completed_at desc);
create index if not exists driver_earnings_ledger_status_available_idx
  on public.driver_earnings_ledger(status, available_at);

alter table public.driver_earnings_ledger enable row level security;
revoke all on public.driver_earnings_ledger from public, anon, authenticated;
grant select on public.driver_earnings_ledger to authenticated;

drop policy if exists "Drivers read their own earnings ledger" on public.driver_earnings_ledger;
create policy "Drivers read their own earnings ledger"
on public.driver_earnings_ledger
for select
to authenticated
using (driver_id = (select auth.uid()));

create or replace function public.refresh_driver_earning_for_booking(p_booking_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_booking public.bookings%rowtype;
  v_payment_count integer := 0;
  v_payment_id uuid;
  v_payment_amount numeric(12,2);
  v_refunded_amount numeric(12,2);
  v_payment_status text;
  v_rate numeric(5,4) := 0.10;
  v_existing_rate numeric(5,4);
  v_existing_paid_at timestamptz;
  v_existing_refunded numeric(12,2);
  v_commission numeric(12,2) := 0;
  v_net numeric(12,2) := 0;
  v_completed_at timestamptz;
  v_available_at timestamptz;
  v_status text;
begin
  select * into v_booking
  from public.bookings
  where id = p_booking_id;

  if not found or v_booking.status is distinct from 'completed'
     or v_booking.driver_id is null then
    return;
  end if;

  select
    count(*)::integer,
    (array_agg(t.id order by t.paid_at desc nulls last, t.created_at desc))[1],
    (array_agg(round(t.amount,2) order by t.paid_at desc nulls last, t.created_at desc))[1],
    (array_agg(round(coalesce(t.amount_refunded,0),2) order by t.paid_at desc nulls last, t.created_at desc))[1],
    (array_agg(t.status order by t.paid_at desc nulls last, t.created_at desc))[1]
  into v_payment_count,v_payment_id,v_payment_amount,v_refunded_amount,v_payment_status
  from public.trip_payment_attempts t
  where t.booking_id = p_booking_id
    and t.payer_id = v_booking.customer_id
    and t.provider = 'paystack'
    and t.status in ('succeeded','partially_refunded','refunded');

  if v_payment_count = 0 then
    return;
  end if;

  select commission_rate,paid_at,refunded_amount
  into v_existing_rate,v_existing_paid_at,v_existing_refunded
  from public.driver_earnings_ledger
  where booking_id = p_booking_id;

  v_rate := coalesce(v_existing_rate,v_rate);
  v_completed_at := v_booking.trip_completed_at;
  v_available_at := coalesce(v_completed_at,pg_catalog.now()) + interval '24 hours';

  -- Never accrue a payable amount if there are duplicate successful charges,
  -- a fare mismatch, an unsupported currency, or an invalid refund aggregate.
  if v_payment_count <> 1
     or v_booking.currency is distinct from 'NGN'
     or v_booking.agreed_fare is null
     or v_payment_amount is null
     or v_payment_amount <= 0
     or round(v_booking.agreed_fare,2) is distinct from v_payment_amount
     or v_refunded_amount is null
     or v_refunded_amount < 0
     or v_refunded_amount > v_payment_amount
     or v_completed_at is null then
    v_status := 'recovery_required';
    v_commission := 0;
    v_net := 0;
  else
    v_commission := round(greatest(0,v_payment_amount-v_refunded_amount)*v_rate,2);
    v_net := greatest(0,v_payment_amount-v_refunded_amount-v_commission);
    v_status := case
      when v_payment_status = 'refunded' or v_refunded_amount = v_payment_amount then 'reversed'
      when pg_catalog.now() >= v_available_at then 'available'
      else 'pending'
    end;
  end if;

  insert into public.driver_earnings_ledger as current_earning(
    booking_id,payment_attempt_id,driver_id,currency,gross_amount,refunded_amount,
    commission_rate,commission_amount,driver_net_amount,status,completed_at,available_at,updated_at
  )
  values(
    p_booking_id,v_payment_id,v_booking.driver_id,'NGN',
    coalesce(v_payment_amount,0),greatest(0,coalesce(v_refunded_amount,0)),
    v_rate,v_commission,v_net,v_status,
    coalesce(v_completed_at,pg_catalog.now()),v_available_at,pg_catalog.now()
  )
  on conflict (booking_id) do update
  set payment_attempt_id = excluded.payment_attempt_id,
      driver_id = case
        when current_earning.driver_id is distinct from excluded.driver_id then current_earning.driver_id
        else excluded.driver_id
      end,
      currency = excluded.currency,
      gross_amount = excluded.gross_amount,
      refunded_amount = excluded.refunded_amount,
      commission_rate = current_earning.commission_rate,
      commission_amount = excluded.commission_amount,
      driver_net_amount = excluded.driver_net_amount,
      status = case
        when current_earning.driver_id is distinct from excluded.driver_id then 'recovery_required'
        when current_earning.paid_at is not null
          and (excluded.status in ('reversed','recovery_required')
            or excluded.refunded_amount > current_earning.refunded_amount)
          then 'recovery_required'
        when current_earning.paid_at is not null then 'paid'
        else excluded.status
      end,
      completed_at = excluded.completed_at,
      available_at = excluded.available_at,
      updated_at = pg_catalog.now();
end;
$function$;

revoke all on function public.refresh_driver_earning_for_booking(uuid) from public, anon, authenticated;

create or replace function public.trigger_refresh_driver_earning_from_payment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  perform public.refresh_driver_earning_for_booking(new.booking_id);
  return new;
end;
$function$;

create or replace function public.trigger_refresh_driver_earning_from_booking()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  perform public.refresh_driver_earning_for_booking(new.id);
  return new;
end;
$function$;

revoke all on function public.trigger_refresh_driver_earning_from_payment() from public, anon, authenticated;
revoke all on function public.trigger_refresh_driver_earning_from_booking() from public, anon, authenticated;

drop trigger if exists trip_payment_attempts_refresh_driver_earning on public.trip_payment_attempts;
create trigger trip_payment_attempts_refresh_driver_earning
after insert or update of status, amount_refunded, paid_at, amount
on public.trip_payment_attempts
for each row
execute function public.trigger_refresh_driver_earning_from_payment();

drop trigger if exists bookings_refresh_driver_earning on public.bookings;
create trigger bookings_refresh_driver_earning
after update of status, trip_completed_at, driver_id, agreed_fare, currency
on public.bookings
for each row
execute function public.trigger_refresh_driver_earning_from_booking();

comment on table public.driver_earnings_ledger is
  'Server-maintained, client-read-only driver accruals based on completed bookings and verified Paystack payments/refunds. Does not initiate payouts.';
comment on column public.driver_earnings_ledger.commission_rate is
  'Development modelling rate: 10%. Requires owner and legal approval before commercial launch.';
comment on column public.driver_earnings_ledger.available_at is
  'Target eligibility timestamp 24 hours after completion; it is not a bank transfer or payout promise.';

commit;
