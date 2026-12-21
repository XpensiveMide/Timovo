-- Post driver net earnings only after a completed trip and a fully verified Paystack payment.
-- Net/fee split is supplied by trusted backend policy; this migration does not invent a commission rate.
create table if not exists public.timovo_platform_revenue_ledger (
 id uuid primary key default gen_random_uuid(),
 booking_id uuid not null references public.bookings(id) on delete restrict,
 payment_reference text not null,
 amount numeric(14,2) not null check (amount >= 0),
 currency text not null default 'NGN' check (currency='NGN'),
 idempotency_key text not null unique,
 description text not null default '',
 created_at timestamptz not null default now(),
 unique(booking_id)
);
alter table public.timovo_platform_revenue_ledger enable row level security;
revoke all on public.timovo_platform_revenue_ledger from public,anon,authenticated;
comment on table public.timovo_platform_revenue_ledger is
 'Private platform-fee accounting ledger. Entries are posted only by the service-role reconciliation RPC.';

create or replace function public.timovo_post_completed_trip_earning(
 p_booking_id uuid,
 p_payment_reference text,
 p_driver_net_amount numeric,
 p_platform_fee_amount numeric
) returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare
 v_booking public.bookings%rowtype;
 v_payment public.trip_payment_attempts%rowtype;
 v_existing public.timovo_driver_earnings_ledger%rowtype;
 v_expected numeric(14,2);
begin
 if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then
  raise exception 'Service role required' using errcode='42501';
 end if;
 if p_booking_id is null or nullif(btrim(p_payment_reference),'') is null
   or p_driver_net_amount is null or p_platform_fee_amount is null
   or p_driver_net_amount < 0 or p_platform_fee_amount < 0 then
  raise exception 'Invalid trip accounting input';
 end if;
 select * into v_booking from public.bookings where id=p_booking_id for update;
 if not found or v_booking.status <> 'completed' or v_booking.trip_completed_at is null
   or v_booking.driver_id is null or v_booking.agreed_fare is null or v_booking.currency <> 'NGN' then
  raise exception 'Booking is not a completed, assigned NGN trip';
 end if;
 select * into v_payment from public.trip_payment_attempts
 where provider='paystack' and provider_reference=p_payment_reference and booking_id=p_booking_id
 for update;
 if not found or v_payment.status <> 'succeeded' or v_payment.currency <> 'NGN'
   or v_payment.amount_refunded <> 0 or v_payment.paid_at is null then
  raise exception 'A fully successful, unreversed Paystack payment is required';
 end if;
 if round((p_driver_net_amount+p_platform_fee_amount)*100) <> round(v_booking.agreed_fare*100)
   or round(v_payment.amount*100) <> round(v_booking.agreed_fare*100) then
  raise exception 'Driver net plus platform fee and payment must exactly match the agreed fare';
 end if;
 if p_driver_net_amount <= 0 then raise exception 'Driver net earnings must be positive'; end if;
 select * into v_existing from public.timovo_driver_earnings_ledger
 where idempotency_key='trip:'||p_booking_id::text||':driver-net';
 if found then
  if v_existing.driver_id <> v_booking.driver_id or v_existing.amount <> p_driver_net_amount then
   raise exception 'Existing driver earning conflicts with this reconciliation';
  end if;
  return jsonb_build_object('posted',false,'already_posted',true,'driver_earning',v_existing.amount);
 end if;
 if exists(select 1 from public.timovo_platform_revenue_ledger where booking_id=p_booking_id) then
  raise exception 'Platform revenue already exists without matching driver earning; manual review required';
 end if;
 insert into public.timovo_driver_earnings_ledger
 (driver_id,booking_id,entry_type,amount,currency,idempotency_key,description)
 values(v_booking.driver_id,p_booking_id,'trip_earning',p_driver_net_amount,'NGN',
  'trip:'||p_booking_id::text||':driver-net','Net driver earnings for completed and paid trip');
 insert into public.timovo_platform_revenue_ledger
 (booking_id,payment_reference,amount,currency,idempotency_key,description)
 values(p_booking_id,p_payment_reference,p_platform_fee_amount,'NGN',
  'trip:'||p_booking_id::text||':platform-fee','Platform fee allocated from completed and paid trip');
 return jsonb_build_object('posted',true,'already_posted',false,
  'driver_earning',p_driver_net_amount,'platform_fee',p_platform_fee_amount);
end;
$$;
revoke all on function public.timovo_post_completed_trip_earning(uuid,text,numeric,numeric) from public,anon,authenticated;
grant execute on function public.timovo_post_completed_trip_earning(uuid,text,numeric,numeric) to service_role;