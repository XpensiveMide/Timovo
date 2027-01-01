CREATE OR REPLACE FUNCTION public.customer_get_driver_offer_summary(p_booking_id uuid, p_driver_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
declare
  v_result jsonb;
begin
  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid()))
     OR EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = (SELECT auth.uid())) THEN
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