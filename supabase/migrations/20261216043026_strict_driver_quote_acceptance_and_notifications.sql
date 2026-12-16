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

  if v_booking.scheduled_at is not null and v_booking.scheduled_at < pg_catalog.now() then
    raise exception 'The scheduled pickup time has passed';
  end if;
  if v_booking.scheduled_at is not null
    and v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes' then
    raise exception 'This scheduled booking is not yet in its driver dispatch window';
  end if;

  select * into v_driver from public.drivers where id = v_driver_id for update;
  if not found or v_driver.verification_status <> 'approved'
    or v_driver.is_available is distinct from true
    or not exists (
       select 1 from public.driver_presence p
       where p.driver_id = v_driver_id
         and p.updated_at >= pg_catalog.now() - interval '90 seconds'
         and p.latitude between -90 and 90
         and p.longitude between -180 and 180
     )
    or exists (
      select 1 from public.bookings active_trip
      where active_trip.driver_id = v_driver_id
        and active_trip.status in ('accepted','arrived','in_progress')
    )
    or pg_catalog.lower(v_driver.operating_state) is distinct from pg_catalog.lower(v_booking.state)
    or pg_catalog.lower(v_driver.operating_city) is distinct from pg_catalog.lower(v_booking.city)
    or not exists (
      select 1 from public.service_cities s
      where pg_catalog.lower(s.state) = pg_catalog.lower(v_booking.state)
        and pg_catalog.lower(s.city) = pg_catalog.lower(v_booking.city)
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

  -- Strict driver-set pricing: the accepted amount is always the original quote.
  v_fare := v_offer.offered_fare;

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
    and v.vehicle_type = case pg_catalog.lower(pg_catalog.btrim(v_booking.vehicle_type))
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
  set status = case when id = p_offer_id then 'accepted' else 'rejected' end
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

create or replace function public.notify_dispatch_offer_events()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_customer_id uuid;
  v_actor uuid := auth.uid();
begin
  select b.customer_id into v_customer_id
  from public.bookings b where b.id = new.booking_id;
  if v_customer_id is null then return new; end if;

  if tg_op = 'INSERT' then
    insert into public.notifications(user_id,booking_id,notification_type,title,body)
    values (v_customer_id,new.booking_id,'driver_fare_offer',
      'A driver sent you a fare offer',
      'A driver has offered ₦' || pg_catalog.to_char(new.offered_fare,'FM999,999,990.00') ||
      '. Open your booking to review the fare and vehicle.');
    return new;
  end if;

  if new.status = 'accepted' and old.status is distinct from 'accepted'
     and v_actor = v_customer_id then
    insert into public.notifications(user_id,booking_id,notification_type,title,body)
    values (new.driver_id,new.booking_id,'driver_offer_accepted',
      'Your fare offer was accepted',
      'The passenger accepted your quoted fare. Open TIMOVO to view the confirmed trip.');
  end if;

  return new;
end;
$function$;

comment on function public.customer_accept_driver_offer(uuid) is
  'Passenger-only acceptance of the original driver-submitted fare; counteroffers are not supported.';
comment on function public.notify_dispatch_offer_events() is
  'Notifies passengers when a driver quote is submitted and drivers when their original quote is accepted.';