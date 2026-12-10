-- TIMOVO scheduled bookings foundation.
-- Reservations are stored now but only released to drivers in the 30-minute dispatch window.
-- This migration is branch-only until reviewed and applied to an isolated staging database.

begin;

alter table public.bookings
  add column if not exists scheduled_at timestamptz;

create index if not exists bookings_scheduled_pending_dispatch_idx
  on public.bookings (state, city, scheduled_at)
  where status = 'pending' and scheduled_at is not null;

-- RLS is the privacy boundary: eligible drivers cannot query future reservations
-- before the 30-minute dispatch window, even if they bypass the frontend.
drop policy if exists "Booking participants and local eligible drivers view bookings"
  on public.bookings;

create policy "Booking participants and local eligible drivers view bookings"
on public.bookings
for select
to authenticated
using (
  customer_id = (select auth.uid())
  or driver_id = (select auth.uid())
  or (
    status = 'pending'
    and (
      scheduled_at is null
      or (
        scheduled_at >= now()
        and scheduled_at <= now() + interval '30 minutes'
      )
    )
    and exists (
      select 1
      from public.drivers d
      join public.service_cities s
        on lower(s.state) = lower(d.operating_state)
       and lower(s.city) = lower(d.operating_city)
       and s.country = 'Nigeria'
       and s.is_active = true
      where d.id = (select auth.uid())
        and d.verification_status = 'approved'
        and d.is_available = true
        and public.driver_has_current_license(d.id)
        and exists (
          select 1
          from public.vehicles v
          where v.driver_id = d.id
            and v.verification_status = 'approved'
            and public.vehicle_has_current_documents(v.id)
            and v.vehicle_type = case lower(btrim(bookings.vehicle_type))
              when 'motorcycle' then 'motorcycle'
              when 'van' then 'van'
              when 'truck' then 'truck'
              when 'car' then 'car'
              when 'economy car' then 'car'
              when 'comfort car' then 'car'
              when 'executive car' then 'car'
              else null
            end
        )
        and lower(d.operating_state) = lower(bookings.state)
        and lower(d.operating_city) = lower(bookings.city)
    )
  )
);

-- Keep immediate bookings unchanged. Scheduled bookings must be at least one hour
-- ahead and no more than 30 days ahead at the moment they are created.
create or replace function public.validate_new_booking()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  if auth.uid() is null or new.customer_id <> auth.uid() then
    raise exception 'You can only create your own booking';
  end if;

  if not exists (
    select 1
    from public.service_cities
    where lower(city) = lower(new.city)
      and lower(state) = lower(new.state)
      and country = 'Nigeria'
      and is_active = true
  ) then
    raise exception 'This city is not currently available';
  end if;

  if new.customer_offer is not null and new.customer_offer <= 0 then
    raise exception 'Fare offer must be greater than zero';
  end if;

  if new.scheduled_at is not null and (
    new.scheduled_at < now() + interval '1 hour'
    or new.scheduled_at > now() + interval '30 days'
  ) then
    raise exception 'Choose a pickup time at least one hour and no more than 30 days ahead';
  end if;

  new.status := 'pending';
  new.driver_id := null;
  return new;
end;
$function$;

-- Drivers may submit an offer only for an immediate booking or a reservation
-- whose pickup is within the next 30 minutes.
create or replace function public.validate_driver_offer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
begin
  if v_user is null or new.driver_id is distinct from v_user then
    raise exception 'You can only submit offers as yourself';
  end if;
  if new.offered_fare is null or new.offered_fare < 100 then
    raise exception 'Offer fare must be at least 100';
  end if;

  -- Lock booking first, then driver, matching acceptance/cancellation ordering.
  select * into v_booking
  from public.bookings
  where id = new.booking_id
  for update;
  if not found then raise exception 'Booking not found'; end if;

  select * into v_driver
  from public.drivers
  where id = v_user
  for update;
  if not found
    or v_driver.verification_status <> 'approved'
    or v_driver.is_available is distinct from true
    or not public.driver_has_current_license(v_user)
    or v_driver.operating_state is distinct from v_booking.state
    or v_driver.operating_city is distinct from v_booking.city
  then
    raise exception 'You are not eligible to offer on this booking or are outside its active operating area';
  end if;

  if new.vehicle_id is null or not exists (
    select 1
    from public.vehicles v
    where v.id = new.vehicle_id
      and v.driver_id = v_user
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
  ) then
    raise exception 'Select your own approved vehicle with current documents that matches this booking';
  end if;

  if v_booking.status <> 'pending' or v_booking.customer_id = v_user then
    raise exception 'This booking is no longer available for offers';
  end if;

  if v_booking.scheduled_at is not null and v_booking.scheduled_at < now() then
    raise exception 'The scheduled pickup time has passed';
  end if;
  if v_booking.scheduled_at is not null
    and v_booking.scheduled_at > now() + interval '30 minutes' then
    raise exception 'Scheduled requests become available to drivers 30 minutes before pickup';
  end if;

  if not exists (
    select 1 from public.service_cities s
    where lower(s.state) = lower(v_booking.state)
      and lower(s.city) = lower(v_booking.city)
      and s.country = 'Nigeria'
      and s.is_active = true
  ) then
    raise exception 'This booking location is not currently active';
  end if;

  new.status := 'pending';
  return new;
end;
$function$;

-- Passenger acceptance rechecks the dispatch window under the booking lock.
-- The exact approved vehicle remains bound to the booking.
create or replace function public.customer_accept_driver_offer(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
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
begin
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
      agreed_fare = v_offer.offered_fare
  where id = v_booking_id;

  update public.driver_offers
  set status = case when id = p_offer_id then 'accepted' else 'rejected' end
  where booking_id = v_booking_id and status = 'pending';

  update public.driver_offers set status = 'rejected'
  where driver_id = v_driver_id and id <> p_offer_id and status = 'pending';

  update public.drivers set is_available = false where id = v_driver_id;

  return jsonb_build_object(
    'booking_id',v_booking_id,'customer_id',v_customer_id,
    'driver_id',v_driver_id,'vehicle_id',v_vehicle_id,
    'status','accepted','offer_id',p_offer_id,
    'agreed_fare',v_offer.offered_fare,'currency','NGN'
  );
end;
$function$;

revoke all on function public.validate_new_booking() from public;
revoke all on function public.validate_driver_offer() from public;
revoke all on function public.customer_accept_driver_offer(uuid) from public;
grant execute on function public.customer_accept_driver_offer(uuid) to authenticated;

commit;
