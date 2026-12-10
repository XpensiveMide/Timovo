alter table public.bookings
 add column if not exists agreed_fare numeric(12,2);

alter table public.bookings
 drop constraint if exists bookings_agreed_fare_check;
alter table public.bookings
 add constraint bookings_agreed_fare_check
 check (agreed_fare is null or agreed_fare >= 100);

create table if not exists public.trip_payment_attempts (
 id uuid primary key default gen_random_uuid(),
 booking_id uuid not null references public.bookings(id) on delete restrict,
 payer_id uuid not null references auth.users(id) on delete restrict,
 provider text,
 provider_reference text,
 idempotency_key text not null unique,
 amount numeric(12,2) not null check (amount >= 100),
 currency text not null default 'NGN' check (currency='NGN'),
 status text not null default 'created'
  check (status in ('created','pending','succeeded','failed','cancelled','partially_refunded','refunded')),
 amount_refunded numeric(12,2) not null default 0
  check (amount_refunded >= 0 and amount_refunded <= amount),
 failure_code text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 paid_at timestamptz,
 refunded_at timestamptz
);

create unique index if not exists trip_payment_provider_reference_unique
 on public.trip_payment_attempts(provider,provider_reference)
 where provider is not null and provider_reference is not null;

create index if not exists trip_payment_attempts_booking_created_idx
 on public.trip_payment_attempts(booking_id,created_at desc);

alter table public.trip_payment_attempts enable row level security;
drop policy if exists "Customers view own trip payment attempts" on public.trip_payment_attempts;
create policy "Customers view own trip payment attempts"
 on public.trip_payment_attempts
 for select to authenticated
 using (payer_id=(select auth.uid()));

revoke all on public.trip_payment_attempts from anon,authenticated;
grant select on public.trip_payment_attempts to authenticated;

create or replace function public.customer_accept_driver_offer(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
 v_customer_id uuid:=auth.uid();
 v_booking_id uuid;
 v_driver_id uuid;
 v_offer public.driver_offers%rowtype;
 v_booking public.bookings%rowtype;
 v_driver public.drivers%rowtype;
begin
 if v_customer_id is null then
  raise exception 'You must be signed in to accept a driver offer';
 end if;
 select o.booking_id,o.driver_id into v_booking_id,v_driver_id
 from public.driver_offers o where o.id=p_offer_id;
 if not found then raise exception 'This driver offer no longer exists'; end if;

 select * into v_booking from public.bookings
 where id=v_booking_id for update;
 if not found or v_booking.customer_id is distinct from v_customer_id
  or v_booking.status<>'pending' or v_booking.driver_id is not null then
  raise exception 'You cannot accept an offer for this booking, or the booking is no longer available';
 end if;

 select * into v_driver from public.drivers where id=v_driver_id for update;
 if not found or v_driver.verification_status<>'approved'
  or v_driver.is_available is distinct from true
  or v_driver.operating_state is distinct from v_booking.state
  or v_driver.operating_city is distinct from v_booking.city
  or not exists (
   select 1 from public.service_cities s
   where lower(s.state)=lower(v_booking.state)
    and lower(s.city)=lower(v_booking.city)
    and s.country='Nigeria' and s.is_active=true
  ) then
  raise exception 'This driver is no longer approved, available, or serving this location';
 end if;

 select * into v_offer from public.driver_offers
 where id=p_offer_id and booking_id=v_booking_id and driver_id=v_driver_id
 for update;
 if not found or v_offer.status<>'pending' then
  raise exception 'This driver offer is no longer available';
 end if;

 perform pg_catalog.set_config('timovo.accept_offer','on',true);
 perform pg_catalog.set_config('timovo.driver_availability','on',true);
 update public.bookings
 set driver_id=v_driver_id,status='accepted',agreed_fare=v_offer.offered_fare
 where id=v_booking_id;

 update public.driver_offers
 set status=case when id=p_offer_id then 'accepted' else 'rejected' end
 where booking_id=v_booking_id and status='pending';
 update public.driver_offers set status='rejected'
 where driver_id=v_driver_id and id<>p_offer_id and status='pending';
 update public.drivers set is_available=false where id=v_driver_id;

 return jsonb_build_object('booking_id',v_booking_id,'customer_id',v_customer_id,
  'driver_id',v_driver_id,'status','accepted','offer_id',p_offer_id,
  'agreed_fare',v_offer.offered_fare,'currency','NGN');
end;
$function$;

revoke all on function public.customer_accept_driver_offer(uuid) from public,anon;
grant execute on function public.customer_accept_driver_offer(uuid) to authenticated;

