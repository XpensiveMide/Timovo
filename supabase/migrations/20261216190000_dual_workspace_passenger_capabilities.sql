-- TIMOVO dual-workspace authorization foundation.
-- Passenger capability is based on authenticated identity, booking ownership and non-admin status.
-- Driver operations still require the driver's own record and existing verification/dispatch checks.
-- This migration is a reviewed development draft; do not apply to production without backup and approval.
BEGIN;

DROP POLICY IF EXISTS "Passenger accounts create their own pending bookings" ON public.bookings;
CREATE POLICY "Passenger accounts create their own pending bookings"
ON public.bookings FOR INSERT TO authenticated
WITH CHECK (
  customer_id = (SELECT auth.uid())
  AND status = 'pending'
  AND driver_id IS NULL
  AND NOT EXISTS (
    SELECT 1 FROM public.admin_users a
    WHERE a.user_id = (SELECT auth.uid())
  )
);

CREATE OR REPLACE FUNCTION public.customer_accept_driver_offer(p_offer_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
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
 then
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

  -- A passenger may accept the original driver quote, or a revised driver
  -- counteroffer. A passenger counter awaiting a driver response is not final.
  if v_offer.negotiation_status = 'driver_countered' then
    if v_offer.driver_counter_fare is null then
      raise exception 'The revised driver fare is no longer available';
    end if;
    v_fare := v_offer.driver_counter_fare;
  elsif v_offer.negotiation_status = 'none' then
    v_fare := v_offer.offered_fare;
  else
    raise exception 'This offer is awaiting a negotiation response';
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
  set status = case when id = p_offer_id then 'accepted' else 'rejected' end,
      negotiation_status = case
        when id = p_offer_id and negotiation_status = 'driver_countered' then 'accepted'
        else negotiation_status
      end,
      counter_response_at = case
        when id = p_offer_id and negotiation_status = 'driver_countered' then pg_catalog.now()
        else counter_response_at
      end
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


CREATE OR REPLACE FUNCTION public.customer_cancel_assigned_booking(p_booking_id uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_customer_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_reason text := pg_catalog.btrim(coalesce(p_reason,''));
BEGIN
  IF v_customer_id IS NULL
     OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=v_customer_id) THEN
    RAISE EXCEPTION 'Only signed-in passenger accounts can cancel a booking' USING ERRCODE='42501';
  END IF;
  IF pg_catalog.char_length(v_reason)<5 OR pg_catalog.char_length(v_reason)>300 THEN
    RAISE EXCEPTION 'Please provide a cancellation reason between 5 and 300 characters';
  END IF;

  SELECT * INTO v_booking FROM public.bookings WHERE id=p_booking_id FOR UPDATE;
  IF NOT FOUND OR v_booking.customer_id IS DISTINCT FROM v_customer_id THEN
    RAISE EXCEPTION 'This booking does not belong to your account';
  END IF;
  IF v_booking.driver_id IS NULL OR v_booking.status NOT IN ('accepted','arrived') THEN
    RAISE EXCEPTION 'Only an assigned trip that has not started can be cancelled here';
  END IF;

  PERFORM pg_catalog.set_config('timovo.accept_offer','on',true);
  UPDATE public.bookings
  SET status='cancelled',cancelled_at=pg_catalog.now(),
      cancelled_by=v_customer_id,cancellation_reason=v_reason
  WHERE id=p_booking_id;

  UPDATE public.driver_offers SET status='rejected'
  WHERE booking_id=p_booking_id AND status='pending';

  RETURN pg_catalog.jsonb_build_object('booking_id',p_booking_id,'status','cancelled');
END;
$function$;


CREATE OR REPLACE FUNCTION public.customer_cancel_pending_booking(p_booking_id uuid, p_reason text DEFAULT 'Customer cancelled before driver assignment'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_customer_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_reason text := pg_catalog.btrim(coalesce(p_reason,''));
BEGIN
  IF v_customer_id IS NULL
     OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=v_customer_id) THEN
    RAISE EXCEPTION 'Only signed-in passenger accounts can cancel a booking' USING ERRCODE='42501';
  END IF;
  IF pg_catalog.char_length(v_reason)<5 OR pg_catalog.char_length(v_reason)>300 THEN
    RAISE EXCEPTION 'Please provide a cancellation reason between 5 and 300 characters';
  END IF;

  SELECT * INTO v_booking FROM public.bookings WHERE id=p_booking_id FOR UPDATE;
  IF NOT FOUND OR v_booking.customer_id IS DISTINCT FROM v_customer_id THEN
    RAISE EXCEPTION 'This booking does not belong to your account';
  END IF;
  IF v_booking.status<>'pending' OR v_booking.driver_id IS NOT NULL THEN
    RAISE EXCEPTION 'Only unassigned pending bookings can be cancelled here';
  END IF;

  PERFORM pg_catalog.set_config('timovo.accept_offer','on',true);
  UPDATE public.bookings
  SET status='cancelled',cancelled_at=pg_catalog.now(),
      cancelled_by=v_customer_id,cancellation_reason=v_reason
  WHERE id=p_booking_id;

  UPDATE public.driver_offers SET status='rejected'
  WHERE booking_id=p_booking_id AND status='pending';

  RETURN pg_catalog.jsonb_build_object('booking_id',p_booking_id,'status','cancelled');
END;
$function$;


CREATE OR REPLACE FUNCTION public.customer_counter_driver_offer(p_offer_id uuid, p_counter_fare numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_customer_id uuid := auth.uid();
  v_offer public.driver_offers%rowtype;
  v_booking public.bookings%rowtype;
  v_booking_id uuid;
BEGIN
  IF v_customer_id IS NULL OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=v_customer_id) THEN
    RAISE EXCEPTION 'Sign in as a passenger to make a counteroffer';
  END IF;
  IF p_counter_fare IS NULL OR p_counter_fare < 100 THEN RAISE EXCEPTION 'Enter a valid counteroffer of at least ₦100'; END IF;
  SELECT o.booking_id INTO v_booking_id FROM public.driver_offers o WHERE o.id=p_offer_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'This driver offer is no longer available'; END IF;
  SELECT * INTO v_booking FROM public.bookings WHERE id=v_booking_id FOR UPDATE;
  IF NOT FOUND OR v_booking.customer_id IS DISTINCT FROM v_customer_id THEN RAISE EXCEPTION 'This booking or driver offer is no longer available'; END IF;
  IF v_booking.status <> 'pending' OR v_booking.driver_id IS NOT NULL THEN RAISE EXCEPTION 'This booking or driver offer is no longer available'; END IF;
  IF v_booking.scheduled_at IS NOT NULL AND v_booking.scheduled_at < pg_catalog.now() THEN RAISE EXCEPTION 'The scheduled pickup time has passed'; END IF;
  IF v_booking.scheduled_at IS NOT NULL AND v_booking.scheduled_at > pg_catalog.now()+interval '30 minutes' THEN RAISE EXCEPTION 'This scheduled booking is not yet in its driver dispatch window'; END IF;
  SELECT * INTO v_offer FROM public.driver_offers WHERE id=p_offer_id AND booking_id=v_booking_id FOR UPDATE;
  IF NOT FOUND OR v_booking.status <> 'pending' OR v_booking.driver_id IS NOT NULL OR v_offer.status <> 'pending' OR v_offer.negotiation_status <> 'none' THEN
    RAISE EXCEPTION 'This booking or driver offer is no longer available';
  END IF;
  IF p_counter_fare >= v_offer.offered_fare THEN RAISE EXCEPTION 'Accept the driver offer instead of sending a higher counteroffer'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.driver_offer_private_terms t WHERE t.offer_id=p_offer_id AND t.driver_id=v_offer.driver_id) THEN
    RAISE EXCEPTION 'This driver offer does not support counteroffers';
  END IF;
  UPDATE public.driver_offers SET passenger_counter_fare=p_counter_fare,negotiation_status='countered',countered_at=pg_catalog.now(),counter_response_at=NULL WHERE id=p_offer_id;
  RETURN pg_catalog.jsonb_build_object('offer_id',p_offer_id,'negotiation_status','countered');
END;
$function$;


CREATE OR REPLACE FUNCTION public.customer_decline_driver_offer(p_offer_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare
  v_customer_id uuid := auth.uid();
  v_booking_id uuid;
  v_driver_id uuid;
  v_booking public.bookings%rowtype;
  v_offer public.driver_offers%rowtype;
begin
  if v_customer_id is null then
    raise exception 'You must be signed in to decline a driver offer' using errcode = '42501';
  end if;

  if exists (select 1 from public.admin_users a where a.user_id = v_customer_id) then
    raise exception 'Only passenger accounts can decline a driver offer' using errcode = '42501';
  end if;

  select o.booking_id, o.driver_id
    into v_booking_id, v_driver_id
  from public.driver_offers o
  where o.id = p_offer_id;

  if not found then
    raise exception 'This driver offer no longer exists';
  end if;

  select * into v_booking
  from public.bookings b
  where b.id = v_booking_id
  for update;

  if not found
     or v_booking.customer_id is distinct from v_customer_id
     or v_booking.status <> 'pending'
     or v_booking.driver_id is not null then
    raise exception 'You cannot decline an offer for this booking, or the booking is no longer available'
      using errcode = '42501';
  end if;

  select * into v_offer
  from public.driver_offers o
  where o.id = p_offer_id
    and o.booking_id = v_booking_id
    and o.driver_id = v_driver_id
  for update;

  if not found or v_offer.status <> 'pending' then
    raise exception 'This driver offer is no longer available';
  end if;

  update public.driver_offers
  set status = 'rejected'
  where id = p_offer_id
    and booking_id = v_booking_id
    and status = 'pending';

  if not found then
    raise exception 'This driver offer has already changed';
  end if;

  return jsonb_build_object(
    'booking_id', v_booking_id,
    'offer_id', p_offer_id,
    'driver_id', v_driver_id,
    'status', 'rejected'
  );
end;
$function$;


CREATE OR REPLACE FUNCTION public.customer_find_nearby_drivers(p_latitude double precision, p_longitude double precision, p_radius_m integer, p_state text, p_city text, p_vehicle_category text)
 RETURNS TABLE(driver_name text, avatar_url text, approximate_latitude double precision, approximate_longitude double precision, distance_m integer, vehicle_type text, vehicle_make text, vehicle_model text, vehicle_color text, location_updated_at timestamp with time zone)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  with eligible as (
    select
      d.id as driver_id,
      p.full_name as driver_name,
      p.avatar_url,
      dp.latitude,
      dp.longitude,
      dp.updated_at,
      v.vehicle_type,
      v.make,
      v.model,
      v.color,
      (6371000 * 2 * asin(sqrt(
        power(sin(radians(dp.latitude - p_latitude) / 2), 2)
        + cos(radians(p_latitude)) * cos(radians(dp.latitude))
        * power(sin(radians(dp.longitude - p_longitude) / 2), 2)
      ))) as distance_m
    from public.driver_presence dp
    join public.drivers d on d.id = dp.driver_id
    join public.profiles p on p.id = d.id
    join lateral (
      select vv.vehicle_type, vv.make, vv.model, vv.color
      from public.vehicles vv
      where vv.driver_id = d.id
        and vv.verification_status = 'approved'
        and public.vehicle_has_current_documents(vv.id)
        and vv.vehicle_type = p_vehicle_category
      order by vv.verified_at desc nulls last, vv.created_at desc
      limit 1
    ) v on true
    where d.verification_status = 'approved'
      and public.driver_has_current_license(d.id)
      and d.is_available = true
      and dp.updated_at >= pg_catalog.now() - interval '90 seconds'
      and (p_state is null or lower(d.operating_state) = lower(p_state))
      and (p_city is null or lower(d.operating_city) = lower(p_city))
      and exists (
        select 1 from public.service_cities sc
        where sc.is_active = true
          and sc.country = 'Nigeria'
          and lower(sc.state) = lower(d.operating_state)
          and lower(sc.city) = lower(d.operating_city)
      )
      and not exists (
        select 1 from public.bookings b
        where b.driver_id = d.id
          and b.status in ('accepted','arrived','in_progress')
      )
  )
  select
    e.driver_name,
    e.avatar_url,
    round(e.latitude::numeric, 3)::double precision,
    round(e.longitude::numeric, 3)::double precision,
    round(e.distance_m)::integer,
    e.vehicle_type,
    e.make,
    e.model,
    e.color,
    e.updated_at
  from eligible e
  where auth.uid() is not null
    and not exists (
      select 1 from public.admin_users a
      where a.user_id = auth.uid()
    )
    and p_latitude between -90 and 90
    and p_longitude between -180 and 180
    and p_radius_m between 500 and 15000
    and p_vehicle_category in ('motorcycle','car','van','truck')
    and e.distance_m <= p_radius_m
  order by e.distance_m asc, e.driver_id asc
  limit 30;
$function$;


CREATE OR REPLACE FUNCTION public.customer_get_assigned_driver_details(p_booking_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare
  v_user uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_result jsonb;
begin
  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid())) THEN
    RAISE EXCEPTION 'Only passenger accounts can use this action' USING ERRCODE = '42501';
  END IF;

  if v_user is null then raise exception 'Sign in to view driver details.'; end if;

  select * into v_booking from public.bookings
  where id = p_booking_id and customer_id = v_user
  for share;

  if not found then raise exception 'Booking not found for this account.'; end if;
  if v_booking.driver_id is null
    or v_booking.status not in ('accepted','arrived','in_progress') then
    raise exception 'Driver details are available only for an assigned active trip.';
  end if;

  -- Preserve details for trips created before exact vehicle binding existed.
  -- These legacy records are explicitly marked unverified until the trip ends.
  if v_booking.vehicle_id is null then
    select jsonb_build_object(
      'driver_name',coalesce(nullif(p.full_name,''),'TIMOVO driver'),
      'driver_phone',p.phone,
      'vehicle_make',v.make,
      'vehicle_model',v.model,
      'vehicle_type',v.vehicle_type,
      'vehicle_color',v.color,
      'plate_number',v.plate_number,
      'verified',d.verification_status = 'approved',
      'vehicle_verified',false,
      'legacy_vehicle_record',true
    ) into v_result
    from public.drivers d
    left join public.profiles p on p.id = d.id
    left join lateral (
      select vehicle_type,make,model,color,plate_number
      from public.vehicles
      where driver_id = d.id
      order by created_at desc
      limit 1
    ) v on true
    where d.id = v_booking.driver_id
      and d.verification_status = 'approved';

    if v_result is null then
      raise exception 'Assigned driver verification could not be confirmed.';
    end if;
    return v_result;
  end if;

  -- New trips must resolve to the exact approved vehicle bound to the booking.
  select jsonb_build_object(
    'driver_name',coalesce(nullif(p.full_name,''),'TIMOVO driver'),
    'driver_phone',p.phone,
    'vehicle_make',v.make,
    'vehicle_model',v.model,
    'vehicle_type',v.vehicle_type,
    'vehicle_color',v.color,
    'plate_number',v.plate_number,
    'verified',d.verification_status = 'approved',
    'vehicle_verified',v.verification_status = 'approved',
    'legacy_vehicle_record',false
  ) into v_result
  from public.drivers d
  join public.vehicles v on v.id = v_booking.vehicle_id
    and v.driver_id = d.id
    and v.verification_status = 'approved'
  left join public.profiles p on p.id = d.id
  where d.id = v_booking.driver_id
    and d.verification_status = 'approved';

  if v_result is null then
    raise exception 'Assigned driver or vehicle verification could not be confirmed.';
  end if;
  return v_result;
end;
$function$;


CREATE OR REPLACE FUNCTION public.customer_get_driver_offer_summary(p_booking_id uuid, p_driver_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_result jsonb;
begin
  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid())) THEN
    RAISE EXCEPTION 'Only passenger accounts can use this action' USING ERRCODE = '42501';
  END IF;

  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1
    from public.bookings b
    join public.driver_offers o on o.booking_id = b.id
    join public.drivers d on d.id = o.driver_id
    where b.id = p_booking_id
      and b.customer_id = (select auth.uid())
      and b.status = 'pending'
      and o.driver_id = p_driver_id
      and o.status = 'pending'
      and d.verification_status = 'approved'
  ) then
    raise exception 'Driver offer is not available for this booking';
  end if;

  select jsonb_build_object(
    'full_name', coalesce(nullif(trim(p.full_name), ''), 'TIMOVO driver'),
    'avatar_url', p.avatar_url,
    'verified_driver', (
      d.verification_status = 'approved'
      and public.driver_has_current_license(d.id)
      and exists (
        select 1 from public.driver_offers current_offer
        join public.vehicles v on v.id = current_offer.vehicle_id
          and v.driver_id = d.id
          and v.verification_status = 'approved'
          and public.vehicle_has_current_documents(v.id)
        where current_offer.booking_id = p_booking_id
          and current_offer.driver_id = d.id
          and current_offer.status = 'pending'
      )
    ),
    'dispatch_ready', (
      d.verification_status = 'approved'
      and d.is_available is true
      and public.driver_has_current_license(d.id)
      and exists (
        select 1 from public.driver_offers current_offer
        join public.vehicles v on v.id = current_offer.vehicle_id
          and v.driver_id = d.id
          and v.verification_status = 'approved'
          and public.vehicle_has_current_documents(v.id)
        where current_offer.booking_id = p_booking_id
          and current_offer.driver_id = d.id
          and current_offer.status = 'pending'
      )
      and exists (
        select 1 from public.driver_presence presence
        where presence.driver_id = d.id
          and presence.updated_at >= pg_catalog.now() - interval '90 seconds'
          and presence.latitude between -90 and 90
          and presence.longitude between -180 and 180
      )
      and not exists (
        select 1 from public.bookings active_trip
        where active_trip.driver_id = d.id
          and active_trip.status in ('accepted','arrived','in_progress')
      )
      and lower(d.operating_state) = lower(b.state)
      and lower(d.operating_city) = lower(b.city)
      and exists (
        select 1 from public.service_cities service_area
        where lower(service_area.state) = lower(b.state)
          and lower(service_area.city) = lower(b.city)
          and service_area.country = 'Nigeria'
          and service_area.is_active = true
      )
    ),
    'rating_average', coalesce(r.rating_average, 0),
    'rating_count', coalesce(r.rating_count, 0)
  )
  into v_result
  from public.drivers d
  join public.bookings b on b.id = p_booking_id
  left join public.profiles p on p.id = d.id
  left join lateral (
    select
      round(avg(tr.rating)::numeric, 2) as rating_average,
      count(*)::integer as rating_count
    from public.trip_reviews tr
    where tr.reviewee_id = d.id
  ) r on true
  where d.id = p_driver_id;

  return v_result;
end;
$function$;


CREATE OR REPLACE FUNCTION public.customer_request_trip_refund(p_booking_id uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_user uuid := auth.uid();
 v_booking public.bookings%rowtype;
 v_payment public.trip_payment_attempts%rowtype;
 v_request_id uuid;
 v_reason text := pg_catalog.btrim(coalesce(p_reason,''));
begin
 if v_user is null
   or exists(select 1 from public.admin_users a where a.user_id=v_user) then
  raise exception 'Passenger account required' using errcode='42501';
 end if;
 if pg_catalog.char_length(v_reason)<5 or pg_catalog.char_length(v_reason)>500 then
  raise exception 'Provide a reason between 5 and 500 characters';
 end if;

 select * into v_booking
 from public.bookings
 where id=p_booking_id and customer_id=v_user
 for update;
 if not found or v_booking.status<>'cancelled' then
  raise exception 'Only your cancelled bookings can be submitted for refund review';
 end if;

 -- Select the newest successful payment that still has a refundable balance.
 -- A later failed checkout must not hide an earlier captured payment.
 select * into v_payment
 from public.trip_payment_attempts
 where booking_id=p_booking_id
   and payer_id=v_user
   and provider='paystack'
   and status in ('succeeded','partially_refunded')
   and amount > amount_refunded
 order by created_at desc
 limit 1
 for update;

 if not found then
  raise exception 'No successful refundable online payment was found';
 end if;

 insert into public.trip_refund_requests
   (payment_attempt_id,booking_id,passenger_id,amount,currency,passenger_reason)
 values
   (v_payment.id,p_booking_id,v_user,v_payment.amount-v_payment.amount_refunded,'NGN',v_reason)
 returning id into v_request_id;

 return pg_catalog.jsonb_build_object(
   'request_id',v_request_id,
   'status','requested',
   'amount',v_payment.amount-v_payment.amount_refunded,
   'currency','NGN'
 );
exception when unique_violation then
 raise exception 'A refund request is already open for this payment';
end
$function$;



-- Fare guidance is available in the passenger workspace for any non-admin account,
-- including accounts that also have a driver record.

CREATE OR REPLACE FUNCTION public.customer_get_fair_fare_guide(p_pickup text, p_destination text, p_city text, p_state text, p_service_type text, p_vehicle_type text)
 RETURNS TABLE(available boolean, sample_count integer, lower_fare numeric, typical_fare numeric, upper_fare numeric, currency text, sample_window_days integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  with comparable as (
    select b.agreed_fare
    from public.bookings b
    where b.status = 'completed'
      and b.agreed_fare is not null
      and b.currency = 'NGN'
      and b.trip_completed_at >= pg_catalog.now() - interval '90 days'
      and lower(regexp_replace(trim(b.pickup), '[[:space:]]+', ' ', 'g')) =
          lower(regexp_replace(trim(p_pickup), '[[:space:]]+', ' ', 'g'))
      and lower(regexp_replace(trim(b.destination), '[[:space:]]+', ' ', 'g')) =
          lower(regexp_replace(trim(p_destination), '[[:space:]]+', ' ', 'g'))
      and lower(b.city) = lower(p_city)
      and lower(coalesce(b.state, '')) = lower(coalesce(p_state, ''))
      and b.service_type = p_service_type
      and lower(coalesce(b.vehicle_type, '')) = lower(coalesce(p_vehicle_type, ''))
  ), stats as (
    select count(*)::integer as n,
      percentile_cont(0.25) within group (order by agreed_fare) as q1,
      percentile_cont(0.50) within group (order by agreed_fare) as med,
      percentile_cont(0.75) within group (order by agreed_fare) as q3
    from comparable
  )
  select
    (s.n >= 10 and auth.uid() is not null and exists (
      select 1 from public.profiles p where p.id = auth.uid() and not exists (select 1 from public.admin_users a where a.user_id = auth.uid())
    )) as available,
    s.n,
    case when s.n >= 10 then round(s.q1::numeric, 2) else null end,
    case when s.n >= 10 then round(s.med::numeric, 2) else null end,
    case when s.n >= 10 then round(s.q3::numeric, 2) else null end,
    'NGN'::text,
    90
  from stats s
  where auth.uid() is not null
    and exists (select 1 from public.profiles p where p.id = auth.uid() and not exists (select 1 from public.admin_users a where a.user_id = auth.uid()));
$function$;


CREATE OR REPLACE FUNCTION public.customer_get_fair_fare_guide_v2(p_pickup text, p_destination text, p_city text, p_state text, p_service_type text, p_vehicle_type text, p_journey_type text, p_destination_city text, p_destination_state text)
 RETURNS TABLE(available boolean, sample_count integer, lower_fare numeric, typical_fare numeric, upper_fare numeric, currency text, sample_window_days integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  WITH comparable AS (
    SELECT b.agreed_fare
    FROM public.bookings b
    WHERE b.status = 'completed'
      AND b.agreed_fare IS NOT NULL
      AND b.currency = 'NGN'
      AND b.trip_completed_at >= pg_catalog.now() - interval '90 days'
      AND lower(regexp_replace(trim(b.pickup), '[[:space:]]+', ' ', 'g')) =
          lower(regexp_replace(trim(p_pickup), '[[:space:]]+', ' ', 'g'))
      AND lower(regexp_replace(trim(b.destination), '[[:space:]]+', ' ', 'g')) =
          lower(regexp_replace(trim(p_destination), '[[:space:]]+', ' ', 'g'))
      AND lower(b.city) = lower(p_city)
      AND lower(coalesce(b.state, '')) = lower(coalesce(p_state, ''))
      AND b.service_type = p_service_type
      AND lower(coalesce(b.vehicle_type, '')) = lower(coalesce(p_vehicle_type, ''))
      AND b.journey_type = p_journey_type
      AND lower(coalesce(b.destination_city, '')) = lower(coalesce(p_destination_city, ''))
      AND lower(coalesce(b.destination_state, '')) = lower(coalesce(p_destination_state, ''))
  ),
  stats AS (
    SELECT count(*)::integer AS n,
      percentile_cont(0.25) within group (order by agreed_fare) AS q1,
      percentile_cont(0.50) within group (order by agreed_fare) AS med,
      percentile_cont(0.75) within group (order by agreed_fare) AS q3
    FROM comparable
  )
  SELECT
    (s.n >= 10 AND auth.uid() IS NOT NULL AND EXISTS (
      SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = auth.uid())
    )) AS available,
    s.n,
    CASE WHEN s.n >= 10 THEN round(s.q1::numeric, 2) ELSE NULL END,
    CASE WHEN s.n >= 10 THEN round(s.med::numeric, 2) ELSE NULL END,
    CASE WHEN s.n >= 10 THEN round(s.q3::numeric, 2) ELSE NULL END,
    'NGN'::text,
    90
  FROM stats s
  WHERE auth.uid() IS NOT NULL
    AND p_journey_type IN ('local', 'intercity')
    AND (p_journey_type <> 'intercity'
      OR (NULLIF(BTRIM(p_destination_city), '') IS NOT NULL
          AND NULLIF(BTRIM(p_destination_state), '') IS NOT NULL))
    AND EXISTS (
      SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = auth.uid())
    );
$function$;



-- Normalize passenger RPC grants for dual-workspace accounts. In particular,
-- customer_counter_driver_offer previously lacked the authenticated EXECUTE grant.
REVOKE ALL ON FUNCTION public.customer_accept_driver_offer(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_cancel_assigned_booking(uuid,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_cancel_pending_booking(uuid,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_counter_driver_offer(uuid,numeric) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_decline_driver_offer(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_find_nearby_drivers(double precision,double precision,integer,text,text,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_get_assigned_driver_details(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_get_driver_offer_summary(uuid,uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_request_trip_refund(uuid,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_get_fair_fare_guide(text,text,text,text,text,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_get_fair_fare_guide_v2(text,text,text,text,text,text,text,text,text) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.customer_accept_driver_offer(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_cancel_assigned_booking(uuid,text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_cancel_pending_booking(uuid,text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_counter_driver_offer(uuid,numeric) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_decline_driver_offer(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_find_nearby_drivers(double precision,double precision,integer,text,text,text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_get_assigned_driver_details(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_get_driver_offer_summary(uuid,uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_request_trip_refund(uuid,text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_get_fair_fare_guide(text,text,text,text,text,text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_get_fair_fare_guide_v2(text,text,text,text,text,text,text,text,text) TO authenticated, service_role;



-- Persist the driver's minimum fare privately when the offer is created.
-- The public offer contains only the offered fare; the minimum is never returned
-- to passengers and is read only by the driver's protected negotiation RPCs.
CREATE OR REPLACE FUNCTION public.driver_submit_fare_offer(
  p_booking_id uuid,
  p_offered_fare numeric,
  p_minimum_fare numeric,
  p_vehicle_id uuid
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_driver_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_offer_id uuid;
BEGIN
  IF v_driver_id IS NULL OR p_booking_id IS NULL OR p_vehicle_id IS NULL
     OR p_offered_fare IS NULL OR p_minimum_fare IS NULL
     OR p_offered_fare < 100 OR p_minimum_fare < 100
     OR p_minimum_fare > p_offered_fare THEN
    RAISE EXCEPTION 'Enter a valid offer and private minimum fare of at least 100';
  END IF;

  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_driver_id)
     OR NOT EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = v_driver_id) THEN
    RAISE EXCEPTION 'Only registered driver accounts can submit fare offers' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_booking
  FROM public.bookings
  WHERE id = p_booking_id
  FOR UPDATE;

  IF NOT FOUND OR v_booking.status <> 'pending' OR v_booking.driver_id IS NOT NULL THEN
    RAISE EXCEPTION 'This booking is no longer accepting offers';
  END IF;

  IF v_booking.scheduled_at IS NOT NULL
     AND (v_booking.scheduled_at < pg_catalog.now()
       OR v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes') THEN
    RAISE EXCEPTION 'This booking is outside its active dispatch window';
  END IF;

  SELECT * INTO v_driver
  FROM public.drivers d
  WHERE d.id = v_driver_id
  FOR UPDATE;

  IF NOT FOUND OR v_driver.verification_status <> 'approved'
     OR v_driver.is_available IS DISTINCT FROM true
     OR NOT EXISTS (
       SELECT 1 FROM public.driver_presence p
       WHERE p.driver_id = v_driver_id
         AND p.updated_at >= pg_catalog.now() - interval '90 seconds'
         AND p.latitude BETWEEN -90 AND 90
         AND p.longitude BETWEEN -180 AND 180
     )
     OR EXISTS (
       SELECT 1 FROM public.bookings active_trip
       WHERE active_trip.driver_id = v_driver_id
         AND active_trip.status IN ('accepted','arrived','in_progress')
     )
     OR pg_catalog.lower(v_driver.operating_state) IS DISTINCT FROM pg_catalog.lower(v_booking.state)
     OR pg_catalog.lower(v_driver.operating_city) IS DISTINCT FROM pg_catalog.lower(v_booking.city)
     OR NOT public.driver_has_current_license(v_driver_id)
     OR NOT EXISTS (
       SELECT 1 FROM public.service_cities s
       WHERE pg_catalog.lower(s.state) = pg_catalog.lower(v_booking.state)
         AND pg_catalog.lower(s.city) = pg_catalog.lower(v_booking.city)
         AND s.country = 'Nigeria' AND s.is_active = true
     ) THEN
    RAISE EXCEPTION 'Your driver approval, licence, availability or operating area is not eligible for this booking';
  END IF;

  SELECT * INTO v_vehicle
  FROM public.vehicles v
  WHERE v.id = p_vehicle_id
    AND v.driver_id = v_driver_id
    AND v.verification_status = 'approved'
    AND public.vehicle_has_current_documents(v.id)
    AND v.vehicle_type = CASE pg_catalog.lower(pg_catalog.btrim(v_booking.vehicle_type))
      WHEN 'motorcycle' THEN 'motorcycle'
      WHEN 'van' THEN 'van'
      WHEN 'truck' THEN 'truck'
      WHEN 'car' THEN 'car'
      WHEN 'economy car' THEN 'car'
      WHEN 'comfort car' THEN 'car'
      WHEN 'executive car' THEN 'car'
      ELSE NULL
    END
  FOR SHARE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Select one of your currently approved vehicles that matches this booking';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.driver_offers o
    WHERE o.booking_id = p_booking_id AND o.driver_id = v_driver_id AND o.status = 'pending'
  ) THEN
    RAISE EXCEPTION 'You already have an active offer for this booking';
  END IF;

  INSERT INTO public.driver_offers (
    booking_id,driver_id,offered_fare,vehicle_id,negotiation_enabled,negotiation_status
  )
  VALUES (p_booking_id,v_driver_id,p_offered_fare,p_vehicle_id,true,'none')
  RETURNING id INTO v_offer_id;

  INSERT INTO public.driver_offer_private_terms (offer_id,driver_id,minimum_fare)
  VALUES (v_offer_id,v_driver_id,p_minimum_fare);

  RETURN v_offer_id;
END;
$function$;

-- Secure fare-negotiation RPCs and expose them only to signed-in clients.
-- The SECURITY DEFINER functions retain their own passenger/driver ownership,
-- verification, availability, and private-minimum checks.
REVOKE ALL ON FUNCTION public.driver_submit_fare_offer(uuid,numeric,numeric,uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_counter_driver_offer(uuid,numeric) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.driver_respond_to_counteroffer(uuid,boolean) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.driver_counter_customer_offer(uuid,numeric) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_decline_driver_counteroffer(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_accept_driver_offer(uuid) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.driver_submit_fare_offer(uuid,numeric,numeric,uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_counter_driver_offer(uuid,numeric) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.driver_respond_to_counteroffer(uuid,boolean) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.driver_counter_customer_offer(uuid,numeric) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_decline_driver_counteroffer(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_accept_driver_offer(uuid) TO authenticated, service_role;

COMMIT;
