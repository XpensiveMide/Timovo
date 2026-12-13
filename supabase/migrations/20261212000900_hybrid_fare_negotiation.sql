-- TIMOVO hybrid fare negotiation: drivers set a private minimum; passengers may counter once.
-- Additive only. Apply through the reviewed release process; never run directly on production.

begin;

alter table public.driver_offers
  add column if not exists passenger_counter_fare numeric,
  add column if not exists driver_counter_fare numeric,
  add column if not exists negotiation_status text not null default 'none',
  add column if not exists negotiation_enabled boolean not null default false,
  add column if not exists countered_at timestamptz,
  add column if not exists counter_response_at timestamptz;

alter table public.driver_offers
  drop constraint if exists driver_offers_negotiation_status_check;
alter table public.driver_offers
  add constraint driver_offers_negotiation_status_check
  check (negotiation_status in ('none','countered','driver_countered','driver_counter_declined','accepted','rejected'));

alter table public.driver_offers
  drop constraint if exists driver_offers_driver_counter_fare_check;
alter table public.driver_offers
  add constraint driver_offers_driver_counter_fare_check
  check (driver_counter_fare is null or driver_counter_fare >= 100);

alter table public.driver_offers
  drop constraint if exists driver_offers_passenger_counter_fare_check;
alter table public.driver_offers
  add constraint driver_offers_passenger_counter_fare_check
  check (passenger_counter_fare is null or passenger_counter_fare >= 100);

create table if not exists public.driver_offer_private_terms (
  offer_id uuid primary key references public.driver_offers(id) on delete cascade,
  driver_id uuid not null references public.drivers(id) on delete cascade,
  minimum_fare numeric not null check (minimum_fare >= 100),
  created_at timestamptz not null default now(),
  constraint driver_offer_private_terms_minimum_unique unique (offer_id, driver_id)
);

alter table public.driver_offer_private_terms enable row level security;
revoke all on public.driver_offer_private_terms from public, anon, authenticated;
grant select on public.driver_offer_private_terms to authenticated;
drop policy if exists "Drivers read their private fare terms" on public.driver_offer_private_terms;
create policy "Drivers read their private fare terms"
  on public.driver_offer_private_terms for select to authenticated
  using (driver_id = (select auth.uid()));

create or replace function public.driver_submit_fare_offer(
  p_booking_id uuid,
  p_offered_fare numeric,
  p_minimum_fare numeric,
  p_vehicle_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_offer_id uuid;
begin
  if v_driver_id is null or p_offered_fare is null or p_minimum_fare is null
     or p_minimum_fare < 100 or p_offered_fare < p_minimum_fare then
    raise exception 'Enter a valid driver fare and minimum acceptable fare';
  end if;

  insert into public.driver_offers (booking_id, driver_id, offered_fare, vehicle_id)
  values (p_booking_id, v_driver_id, p_offered_fare, p_vehicle_id)
  returning id into v_offer_id;

  insert into public.driver_offer_private_terms (offer_id, driver_id, minimum_fare)
  values (v_offer_id, v_driver_id, p_minimum_fare);

  update public.driver_offers set negotiation_enabled = true where id = v_offer_id;
  return v_offer_id;
end;
$function$;

create or replace function public.customer_counter_driver_offer(
  p_offer_id uuid,
  p_counter_fare numeric
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_customer_id uuid := auth.uid();
  v_offer public.driver_offers%rowtype;
  v_booking public.bookings%rowtype;
  v_booking_id uuid;
begin
  if v_customer_id is null or not exists (
    select 1 from public.profiles p where p.id = v_customer_id and p.role = 'customer'
  ) then
    raise exception 'Sign in as a passenger to make a counteroffer';
  end if;
  if p_counter_fare is null or p_counter_fare < 100 then
    raise exception 'Enter a valid counteroffer of at least ₦100';
  end if;

  select o.booking_id into v_booking_id from public.driver_offers o where o.id = p_offer_id;
  if not found then raise exception 'This driver offer is no longer available'; end if;

  select * into v_booking from public.bookings where id = v_booking_id for update;
  if not found or v_booking.customer_id is distinct from v_customer_id then
    raise exception 'This booking or driver offer is no longer available';
  end if;

  select * into v_offer from public.driver_offers where id = p_offer_id and booking_id = v_booking_id for update;
  if not found or v_booking.status <> 'pending' or v_booking.driver_id is not null
     or v_offer.status <> 'pending' or v_offer.negotiation_status <> 'none' then
    raise exception 'This booking or driver offer is no longer available';
  end if;

  if p_counter_fare >= v_offer.offered_fare then
    raise exception 'Accept the driver offer instead of sending a higher counteroffer';
  end if;

  -- Do not compare against or reveal the driver's private minimum here.
  -- The driver decides whether to accept or decline the passenger's proposed fare.
  if not exists (
    select 1 from public.driver_offer_private_terms t
    where t.offer_id = p_offer_id and t.driver_id = v_offer.driver_id
  ) then
    raise exception 'This driver offer does not support counteroffers';
  end if;

  update public.driver_offers
  set passenger_counter_fare = p_counter_fare,
      negotiation_status = 'countered',
      countered_at = pg_catalog.now(),
      counter_response_at = null
  where id = p_offer_id;

  return jsonb_build_object('offer_id',p_offer_id,'negotiation_status','countered');
end;
$function$;

create or replace function public.driver_respond_to_counteroffer(
  p_offer_id uuid,
  p_accept boolean
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_offer public.driver_offers%rowtype;
  v_booking public.bookings%rowtype;
  v_booking_id uuid;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_minimum numeric;
  v_fare numeric;
begin
  if v_driver_id is null then raise exception 'Sign in as a driver'; end if;
  if p_accept is null then raise exception 'Choose whether to accept or decline the counteroffer'; end if;

  select o.booking_id into v_booking_id from public.driver_offers o
  where o.id = p_offer_id and o.driver_id = v_driver_id;
  if not found then raise exception 'There is no active passenger counteroffer for this driver offer'; end if;

  select * into v_booking from public.bookings where id = v_booking_id for update;
  if not found or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'This booking is no longer available';
  end if;

  select * into v_offer from public.driver_offers
  where id = p_offer_id and booking_id = v_booking_id and driver_id = v_driver_id for update;
  if not found or v_offer.status <> 'pending' or v_offer.negotiation_status <> 'countered'
     or v_offer.passenger_counter_fare is null then
    raise exception 'This booking is no longer available';
  end if;

  -- A driver must always be able to decline, even when the passenger's
  -- proposed fare is below the driver's private minimum.
  if not p_accept then
    update public.driver_offers
    set negotiation_status = 'rejected',
        counter_response_at = pg_catalog.now()
    where id = p_offer_id;
    return jsonb_build_object('offer_id',p_offer_id,'negotiation_status','rejected');
  end if;

  -- The private minimum is relevant only when the driver chooses to accept.
  select t.minimum_fare into v_minimum
  from public.driver_offer_private_terms t
  where t.offer_id = p_offer_id and t.driver_id = v_driver_id;
  if v_minimum is null or v_offer.passenger_counter_fare < v_minimum then
    raise exception 'This counteroffer cannot be accepted';
  end if;

  select * into v_driver from public.drivers
  where id = v_driver_id for update;
  if not found or v_driver.verification_status <> 'approved'
     or v_driver.is_available is distinct from true
     or lower(v_driver.operating_state) is distinct from lower(v_booking.state)
     or lower(v_driver.operating_city) is distinct from lower(v_booking.city)
     or not public.driver_has_current_license(v_driver_id)
     or (v_booking.scheduled_at is not null and v_booking.scheduled_at < pg_catalog.now())
     or (v_booking.scheduled_at is not null and v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes')
     or not exists (select 1 from public.service_cities s where lower(s.state)=lower(v_booking.state) and lower(s.city)=lower(v_booking.city) and s.country='Nigeria' and s.is_active=true) then
    raise exception 'You are no longer eligible to accept this booking';
  end if;

  select * into v_vehicle from public.vehicles v
  where v.id = v_offer.vehicle_id and v.driver_id = v_driver_id
    and v.verification_status = 'approved'
    and public.vehicle_has_current_documents(v.id)
    and v.vehicle_type = case lower(btrim(v_booking.vehicle_type))
      when 'motorcycle' then 'motorcycle'
      when 'van' then 'van'
      when 'truck' then 'truck'
      when 'car' then 'car'
      when 'economy car' then 'car'
      when 'comfort car' then 'car'
      when 'executive car' then 'car'
      else null
    end
  for share;
  if not found then raise exception 'Your selected vehicle is no longer eligible'; end if;

  v_fare := v_offer.passenger_counter_fare;
  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  perform pg_catalog.set_config('timovo.driver_availability','on',true);

  update public.bookings
  set driver_id = v_driver_id,
      vehicle_id = v_offer.vehicle_id,
      status = 'accepted',
      agreed_fare = v_fare
  where id = v_booking.id;

  update public.driver_offers
  set status = case when id = p_offer_id then 'accepted' else 'rejected' end,
      negotiation_status = case when id = p_offer_id then 'accepted' else negotiation_status end,
      counter_response_at = case when id = p_offer_id then pg_catalog.now() else counter_response_at end
  where booking_id = v_booking.id and status = 'pending';

  -- Match the established acceptance path: once a driver is assigned, close
  -- that driver's other pending offers so they cannot accept multiple trips.
  update public.driver_offers
  set status = 'rejected'
  where driver_id = v_driver_id and id <> p_offer_id and status = 'pending';

  update public.drivers set is_available = false where id = v_driver_id;

  return jsonb_build_object(
    'booking_id',v_booking.id,'driver_id',v_driver_id,'vehicle_id',v_offer.vehicle_id,
    'offer_id',p_offer_id,'status','accepted','agreed_fare',v_fare,'currency','NGN'
  );
end;
$function$;


-- A driver may counter the passenger once. The private minimum is checked
-- only in this driver-owned RPC and is never returned to the passenger.
create or replace function public.driver_counter_customer_offer(
  p_offer_id uuid,
  p_counter_fare numeric
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_booking_id uuid;
  v_booking public.bookings%rowtype;
  v_offer public.driver_offers%rowtype;
  v_minimum numeric;
begin
  if v_driver_id is null or p_counter_fare is null or p_counter_fare < 100 then
    raise exception 'Enter a valid counteroffer of at least ₦100';
  end if;

  select o.booking_id into v_booking_id
  from public.driver_offers o
  where o.id = p_offer_id and o.driver_id = v_driver_id;
  if not found then raise exception 'This driver offer is no longer available'; end if;

  select * into v_booking from public.bookings
  where id = v_booking_id for update;
  if not found or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'This booking is no longer available';
  end if;

  select * into v_offer from public.driver_offers
  where id = p_offer_id and booking_id = v_booking_id and driver_id = v_driver_id
  for update;
  if not found or v_offer.status <> 'pending'
     or v_offer.negotiation_status <> 'countered'
     or v_offer.passenger_counter_fare is null then
    raise exception 'There is no active passenger counteroffer to revise';
  end if;

  select t.minimum_fare into v_minimum
  from public.driver_offer_private_terms t
  where t.offer_id = p_offer_id and t.driver_id = v_driver_id;
  if v_minimum is null or p_counter_fare < v_minimum then
    raise exception 'Your counteroffer must meet your private minimum fare';
  end if;
  if p_counter_fare <= v_offer.passenger_counter_fare
     or p_counter_fare >= v_offer.offered_fare then
    raise exception 'Your counteroffer must be higher than the passenger offer and lower than your original fare';
  end if;

  if not exists (
    select 1 from public.drivers d
    where d.id = v_driver_id and d.verification_status = 'approved'
      and d.is_available is true
      and lower(d.operating_state) = lower(v_booking.state)
      and lower(d.operating_city) = lower(v_booking.city)
      and public.driver_has_current_license(v_driver_id)
  ) then
    raise exception 'You are no longer eligible to negotiate this booking';
  end if;

  update public.driver_offers
  set driver_counter_fare = p_counter_fare,
      negotiation_status = 'driver_countered',
      counter_response_at = pg_catalog.now()
  where id = p_offer_id;

  return pg_catalog.jsonb_build_object(
    'offer_id',p_offer_id,'negotiation_status','driver_countered'
  );
end;
$function$;

-- Passenger can decline a driver's revised fare; the original driver fare
-- remains available through customer_accept_driver_offer.
create or replace function public.customer_decline_driver_counteroffer(
  p_offer_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_customer_id uuid := auth.uid();
  v_booking_id uuid;
  v_booking public.bookings%rowtype;
  v_offer public.driver_offers%rowtype;
begin
  if v_customer_id is null then raise exception 'Sign in as a passenger'; end if;

  select o.booking_id into v_booking_id
  from public.driver_offers o where o.id = p_offer_id;
  if not found then raise exception 'This revised fare is no longer available'; end if;

  select * into v_booking from public.bookings
  where id = v_booking_id for update;
  if not found or v_booking.customer_id is distinct from v_customer_id
     or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'This booking is no longer available';
  end if;

  select * into v_offer from public.driver_offers
  where id = p_offer_id and booking_id = v_booking_id for update;
  if not found or v_offer.status <> 'pending'
     or v_offer.negotiation_status <> 'driver_countered'
     or v_offer.driver_counter_fare is null then
    raise exception 'There is no active driver counteroffer to decline';
  end if;

  update public.driver_offers
  set negotiation_status = 'driver_counter_declined',
      counter_response_at = pg_catalog.now()
  where id = p_offer_id;

  return pg_catalog.jsonb_build_object(
    'offer_id',p_offer_id,'negotiation_status','driver_counter_declined'
  );
end;
$function$;

-- Preserve the established acceptance checks and assignment transaction;
-- only the mutually accepted fare source is different for a driver counter.
create or replace function public.customer_accept_driver_offer(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'pg_catalog'
as $function$
declare
  v_customer_id uuid := auth.uid();
  v_booking_id uuid;
  v_driver_id uuid;
  v_vehicle_id uuid;
  v_offer public.driver_offers%rowtype;
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_fare numeric;
begin
  if exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
     or exists (select 1 from public.drivers d where d.id = (select auth.uid())) then
    raise exception 'Only passenger accounts can use this action' using errcode = '42501';
  end if;

  if v_customer_id is null then
    raise exception 'You must be signed in to accept a driver offer';
  end if;

  select o.booking_id,o.driver_id into v_booking_id,v_driver_id
  from public.driver_offers o where o.id = p_offer_id;
  if not found then raise exception 'This driver offer no longer exists'; end if;

  select * into v_booking from public.bookings
  where id = v_booking_id for update;
  if not found or v_booking.customer_id is distinct from v_customer_id
    or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'You cannot accept an offer for this booking, or the booking is no longer available';
  end if;

  if v_booking.scheduled_at is not null and v_booking.scheduled_at < now() then
    raise exception 'The scheduled pickup time has passed';
  end if;
  if v_booking.scheduled_at is not null
    and v_booking.scheduled_at > now() + interval '30 minutes' then
    raise exception 'This scheduled booking is not yet in its driver dispatch window';
  end if;

  select * into v_driver from public.drivers where id = v_driver_id for update;
  if not found or v_driver.verification_status <> 'approved'
    or v_driver.is_available is distinct from true
    or lower(v_driver.operating_state) is distinct from lower(v_booking.state)
    or lower(v_driver.operating_city) is distinct from lower(v_booking.city)
    or not exists (
      select 1 from public.service_cities s
      where lower(s.state) = lower(v_booking.state)
        and lower(s.city) = lower(v_booking.city)
        and s.country = 'Nigeria' and s.is_active = true
    ) then
    raise exception 'This driver is no longer approved, available, or serving this location';
  end if;

  select * into v_offer from public.driver_offers
  where id = p_offer_id and booking_id = v_booking_id and driver_id = v_driver_id
  for update;
  if not found or v_offer.status <> 'pending' then
    raise exception 'This driver offer is no longer available';
  end if;

  if v_offer.negotiation_status = 'driver_countered' then
    if v_offer.driver_counter_fare is null then
      raise exception 'The revised driver fare is no longer available';
    end if;
    v_fare := v_offer.driver_counter_fare;
  elsif v_offer.negotiation_status in ('none','countered','rejected','driver_counter_declined') then
    v_fare := v_offer.offered_fare;
  else
    raise exception 'Respond to the active counteroffer before accepting this fare';
  end if;

  v_vehicle_id := v_offer.vehicle_id;
  if v_vehicle_id is null then
    raise exception 'The offer has no assigned vehicle';
  end if;

  select * into v_vehicle
  from public.vehicles v
  where v.id = v_vehicle_id
    and v.driver_id = v_driver_id
    and v.verification_status = 'approved'
    and public.vehicle_has_current_documents(v.id)
    and public.driver_has_current_license(v_driver_id)
    and v.vehicle_type = case lower(btrim(v_booking.vehicle_type))
      when 'motorcycle' then 'motorcycle'
      when 'van' then 'van'
      when 'truck' then 'truck'
      when 'car' then 'car'
      when 'economy car' then 'car'
      when 'comfort car' then 'car'
      when 'executive car' then 'car'
      else null
    end
  for share;

  if not found then
    raise exception 'The vehicle selected for this offer is no longer approved or does not match the booking';
  end if;

  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  perform pg_catalog.set_config('timovo.driver_availability','on',true);

  update public.bookings
  set driver_id = v_driver_id,
      vehicle_id = v_vehicle_id,
      status = 'accepted',
      agreed_fare = v_fare
  where id = v_booking_id;

  update public.driver_offers
  set status = case when id = p_offer_id then 'accepted' else 'rejected' end,
      negotiation_status = case when id = p_offer_id then 'accepted' else negotiation_status end,
      counter_response_at = case when id = p_offer_id then now() else counter_response_at end,
      passenger_counter_fare = case when id = p_offer_id and v_offer.negotiation_status = 'countered' then null else passenger_counter_fare end
  where booking_id = v_booking_id and status = 'pending';

  update public.driver_offers set status = 'rejected'
  where driver_id = v_driver_id and id <> p_offer_id and status = 'pending';

  update public.drivers set is_available = false where id = v_driver_id;

  return jsonb_build_object(
    'booking_id',v_booking_id,'customer_id',v_customer_id,
    'driver_id',v_driver_id,'vehicle_id',v_vehicle_id,
    'status','accepted','offer_id',p_offer_id,
    'agreed_fare',v_fare,'currency','NGN'
  );
end;
$function$;

revoke all on function public.driver_counter_customer_offer(uuid,numeric) from public, anon;
revoke all on function public.customer_decline_driver_counteroffer(uuid) from public, anon;
revoke all on function public.customer_accept_driver_offer(uuid) from public, anon;
grant execute on function public.driver_counter_customer_offer(uuid,numeric) to authenticated;
grant execute on function public.customer_decline_driver_counteroffer(uuid) to authenticated;
grant execute on function public.customer_accept_driver_offer(uuid) to authenticated;

revoke all on function public.driver_submit_fare_offer(uuid,numeric,numeric,uuid) from public, anon;
revoke all on function public.customer_counter_driver_offer(uuid,numeric) from public, anon;
revoke all on function public.driver_respond_to_counteroffer(uuid,boolean) from public, anon;
grant execute on function public.driver_submit_fare_offer(uuid,numeric,numeric,uuid) to authenticated;
grant execute on function public.customer_counter_driver_offer(uuid,numeric) to authenticated;
grant execute on function public.driver_respond_to_counteroffer(uuid,boolean) to authenticated;

comment on table public.driver_offer_private_terms is
  'Driver-only minimum acceptable fares. Never expose these values to passengers.';

commit;
