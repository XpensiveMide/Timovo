-- Secure preparation of ordinary online trip-earnings payouts.
-- This migration does NOT initiate Paystack transfers.
alter table public.driver_payout_transfers
  add column if not exists payment_attempt_id uuid references public.trip_payment_attempts(id) on delete restrict,
  add column if not exists fare_quote_id uuid references private.fairfare_quotes(id) on delete restrict,
  add column if not exists gross_fare numeric(12,2),
  add column if not exists platform_fee numeric(12,2),
  add column if not exists driver_net numeric(12,2),
  add column if not exists commission_rate numeric(7,6);

alter table public.driver_payout_transfers
  add constraint driver_payout_transfers_trip_earnings_snapshot_check
  check (
    purpose <> 'trip_earnings'
    or (
      compensation_id is null
      and booking_id is not null
      and payment_attempt_id is not null
      and fare_quote_id is not null
      and gross_fare > 0
      and platform_fee >= 0
      and platform_fee <= gross_fare
      and driver_net > 0
      and gross_fare = platform_fee + driver_net
      and commission_rate >= 0
      and commission_rate <= 0.25
      and amount_kobo = round(driver_net * 100)::bigint
    )
  );

create unique index if not exists driver_payout_transfers_trip_earnings_booking_uidx
  on public.driver_payout_transfers(booking_id)
  where purpose='trip_earnings';

create unique index if not exists driver_payout_transfers_payment_attempt_uidx
  on public.driver_payout_transfers(payment_attempt_id)
  where payment_attempt_id is not null;

create unique index if not exists driver_payout_transfers_fare_quote_uidx
  on public.driver_payout_transfers(fare_quote_id)
  where fare_quote_id is not null;

create or replace function public.admin_prepare_trip_earnings_payout(p_booking_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_booking public.bookings%rowtype;
  v_offer public.driver_offers%rowtype;
  v_quote private.fairfare_quotes%rowtype;
  v_payment public.trip_payment_attempts%rowtype;
  v_recipient public.driver_payout_recipients%rowtype;
  v_gross numeric(12,2);
  v_fee numeric(12,2);
  v_net numeric(12,2);
  v_reference text;
  v_transfer_id uuid;
  v_success_count integer;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active' using errcode='42501';
  end if;
  if auth.uid() is null
     or not exists(select 1 from public.admin_users a where a.user_id=auth.uid())
     or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then
    raise exception 'Administrator MFA required' using errcode='42501';
  end if;

  select * into v_booking
  from public.bookings b
  where b.id=p_booking_id
  for update;
  if not found or v_booking.status<>'completed'
     or v_booking.driver_id is null
     or v_booking.agreed_fare is null
     or v_booking.trip_completed_at is null
     or v_booking.currency<>'NGN' then
    raise exception 'Only a completed NGN trip with an assigned driver and agreed fare can be prepared';
  end if;

  if exists(select 1 from public.driver_payout_transfers t
            where t.booking_id=p_booking_id and t.purpose='trip_earnings') then
    raise exception 'A trip-earnings payout has already been prepared for this booking';
  end if;
  if exists(select 1 from public.driver_payout_ledger l where l.booking_id=p_booking_id) then
    raise exception 'A payout ledger entry already exists for this booking';
  end if;

  select * into v_offer
  from public.driver_offers o
  where o.booking_id=v_booking.id
    and o.driver_id=v_booking.driver_id
    and o.vehicle_id=v_booking.vehicle_id
    and o.status='accepted'
    and v_booking.agreed_fare in (
      o.offered_fare,
      o.passenger_counter_fare,
      o.driver_counter_fare
    )
  order by o.created_at desc
  limit 1;
  if not found then
    raise exception 'No accepted driver offer matches the completed trip and agreed fare';
  end if;

  select * into v_quote
  from private.fairfare_quotes q
  where q.booking_id=v_booking.id
    and q.driver_id=v_booking.driver_id
    and q.vehicle_id=v_booking.vehicle_id
    and q.consumed_offer_id=v_offer.id
    and q.consumed_at is not null
    and q.currency='NGN'
  order by q.created_at desc
  limit 1;
  if not found then
    raise exception 'A consumed server-issued FairFare quote matching the accepted offer is required';
  end if;

  select count(*) into v_success_count
  from public.trip_payment_attempts p
  where p.booking_id=v_booking.id
    and p.payer_id=v_booking.customer_id
    and p.provider='paystack'
    and p.currency='NGN'
    and p.status='succeeded';
  if v_success_count<>1 then
    raise exception 'Exactly one successful Paystack passenger payment is required';
  end if;

  select * into v_payment
  from public.trip_payment_attempts p
  where p.booking_id=v_booking.id
    and p.payer_id=v_booking.customer_id
    and p.provider='paystack'
    and p.currency='NGN'
    and p.status='succeeded'
  for update;
  if not found
     or v_payment.amount<>v_booking.agreed_fare
     or v_payment.amount_refunded<>0
     or v_payment.paid_at is null
     or nullif(btrim(v_payment.provider_reference),'') is null then
    raise exception 'Passenger payment must exactly match the agreed fare and have no refunds';
  end if;

  select * into v_recipient
  from public.driver_payout_recipients r
  where r.driver_id=v_booking.driver_id
    and r.provider='paystack'
    and r.currency='NGN'
    and r.status='active';
  if not found then
    raise exception 'The driver must have an active verified Paystack payout recipient';
  end if;

  v_gross := round(v_booking.agreed_fare,2);
  if v_quote.commission_rate<0 or v_quote.commission_rate>0.25 then
    raise exception 'The FairFare commission snapshot is outside the approved range';
  end if;
  v_fee := round(v_gross*v_quote.commission_rate,2);
  v_net := round(v_gross-v_fee,2);
  if v_net<=0 or v_net<v_quote.required_driver_net then
    raise exception 'The reconciled driver net does not meet the FairFare earnings floor';
  end if;

  v_reference := 'TIMO-EARN-' || replace(gen_random_uuid()::text,'-','');
  insert into public.driver_payout_transfers(
    reference,purpose,booking_id,driver_id,amount_kobo,currency,status,provider,
    prepared_by,payment_attempt_id,fare_quote_id,gross_fare,platform_fee,driver_net,commission_rate
  ) values (
    v_reference,'trip_earnings',v_booking.id,v_booking.driver_id,
    round(v_net*100)::bigint,'NGN','prepared','paystack',
    auth.uid(),v_payment.id,v_quote.id,v_gross,v_fee,v_net,v_quote.commission_rate
  ) returning id into v_transfer_id;

  return v_transfer_id;
end;
$function$;

revoke all on function public.admin_prepare_trip_earnings_payout(uuid) from public, anon;
grant execute on function public.admin_prepare_trip_earnings_payout(uuid) to authenticated;
