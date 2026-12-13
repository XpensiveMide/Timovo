-- TIMOVO driver earnings ledger (accrual only; no automated payouts).
-- Records net driver earnings only after both payment confirmation and trip completion.
-- Uses a configurable-by-migration 10% platform commission snapshot for each trip.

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
  available_at timestamptz,
  paid_at timestamptz,
  payout_reference text,
  created_at timestamptz not null default pg_catalog.now(),
  updated_at timestamptz not null default pg_catalog.now()
);

create index if not exists driver_earnings_ledger_driver_created_idx
  on public.driver_earnings_ledger(driver_id, created_at desc);
create index if not exists driver_earnings_ledger_status_available_idx
  on public.driver_earnings_ledger(status, available_at);

alter table public.driver_earnings_ledger enable row level security;
revoke all on public.driver_earnings_ledger from public, anon;
revoke insert, update, delete, truncate, references, trigger on public.driver_earnings_ledger from authenticated;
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
  v_payment public.trip_payment_attempts%rowtype;
  v_gross numeric(12,2);
  v_refunded numeric(12,2);
  v_rate numeric(5,4) := 0.10;
  v_commission numeric(12,2);
  v_net numeric(12,2);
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

  select * into v_payment
  from public.trip_payment_attempts
  where booking_id = p_booking_id
    and payer_id = v_booking.customer_id
    and provider = 'paystack'
    and status in ('succeeded','partially_refunded','refunded')
  order by paid_at desc nulls last, created_at desc
  limit 1;

  if not found then
    return;
  end if;

  v_gross := greatest(0, round(v_payment.amount - coalesce(v_payment.amount_refunded,0),2));
  v_refunded := greatest(0, round(coalesce(v_payment.amount_refunded,0),2));
  v_commission := round(v_gross * v_rate,2);
  v_net := greatest(0, v_gross - v_commission);
  v_completed_at := coalesce(v_booking.trip_completed_at, pg_catalog.now());
  v_available_at := v_completed_at + interval '24 hours';
  v_status := case
    when v_gross <= 0 then 'reversed'
    when pg_catalog.now() >= v_available_at then 'available'
    else 'pending'
  end;

  insert into public.driver_earnings_ledger(
    booking_id,payment_attempt_id,driver_id,currency,gross_amount,refunded_amount,
    commission_rate,commission_amount,driver_net_amount,status,completed_at,available_at,updated_at
  )
  values(
    p_booking_id,v_payment.id,v_booking.driver_id,'NGN',v_gross,v_refunded,
    v_rate,v_commission,v_net,v_status,v_completed_at,v_available_at,pg_catalog.now()
  )
  on conflict (booking_id) do update
  set payment_attempt_id = excluded.payment_attempt_id,
      driver_id = excluded.driver_id,
      currency = excluded.currency,
      gross_amount = excluded.gross_amount,
      refunded_amount = excluded.refunded_amount,
      commission_rate = excluded.commission_rate,
      commission_amount = excluded.commission_amount,
      driver_net_amount = excluded.driver_net_amount,
      status = case
        when public.driver_earnings_ledger.paid_at is not null and excluded.status = 'reversed'
          then 'recovery_required'
        when public.driver_earnings_ledger.paid_at is not null
          and excluded.refunded_amount > public.driver_earnings_ledger.refunded_amount
          then 'recovery_required'
        when public.driver_earnings_ledger.paid_at is not null
          then 'paid'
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
after insert or update of status, amount_refunded, paid_at
on public.trip_payment_attempts
for each row
execute function public.trigger_refresh_driver_earning_from_payment();

drop trigger if exists bookings_refresh_driver_earning on public.bookings;
create trigger bookings_refresh_driver_earning
after update of status, trip_completed_at, driver_id
on public.bookings
for each row
execute function public.trigger_refresh_driver_earning_from_booking();

comment on table public.driver_earnings_ledger is
  'Immutable-by-client driver earning accruals. Amounts reconcile from verified Paystack payment/refund records and completed bookings. Does not initiate payouts.';
comment on column public.driver_earnings_ledger.commission_rate is
  'Platform commission snapshot; currently 10% for development modelling and subject to product/legal approval before launch.';
comment on column public.driver_earnings_ledger.available_at is
  '24-hour post-completion hold target. Available does not mean funds have been transferred to the driver.';

commit;
