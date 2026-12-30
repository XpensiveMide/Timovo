-- Keep the passenger-facing offer summary aligned with the same service-mode
-- compliance gate used by offer creation and final booking assignment.
-- This does not alter pricing, negotiation, or the acceptance transaction.

create or replace function public.customer_get_driver_offer_summary(
  p_booking_id uuid,
  p_driver_id uuid
)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare
  v_result jsonb;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active. Sign in again.'
      using errcode = '42501';
  end if;

  if exists (
    select 1 from public.admin_users a where a.user_id = (select auth.uid())
  ) or exists (
    select 1 from public.drivers d where d.id = (select auth.uid())
  ) then
    raise exception 'Only passenger accounts can use this action'
      using errcode = '42501';
  end if;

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
      and b.driver_id is null
      and (b.scheduled_at is null or b.scheduled_at > pg_catalog.now())
      and (b.scheduled_at is null or b.scheduled_at <= pg_catalog.now() + interval '30 minutes')
      and o.driver_id = p_driver_id
      and o.status = 'pending'
      and d.verification_status = 'approved'
      and d.is_available is true
      and public.driver_has_current_license(d.id)
      and pg_catalog.lower(d.operating_state) = pg_catalog.lower(b.state)
      and pg_catalog.lower(d.operating_city) = pg_catalog.lower(b.city)
      and exists (
        select 1
        from public.vehicles v
        join public.driver_offers current_offer
          on current_offer.vehicle_id = v.id
         and current_offer.booking_id = b.id
         and current_offer.driver_id = d.id
         and current_offer.status = 'pending'
        where v.driver_id = d.id
          and v.verification_status = 'approved'
          and public.vehicle_has_current_documents(v.id)
          and v.vehicle_type = case
            when b.service_type = 'express'
              and pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,''))) = 'motorcycle'
              then 'motorcycle'
            when b.service_type = 'ride'
              and pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,'')))
                in ('car','economy car','comfort car','executive car')
              then 'car'
            else null
          end
      )
      and exists (
        select 1
        from public.driver_presence presence
        where presence.driver_id = d.id
          and presence.updated_at >= pg_catalog.now() - interval '90 seconds'
          and presence.latitude between -90 and 90
          and presence.longitude between -180 and 180
      )
      and exists (
        select 1
        from public.service_cities service_area
        where pg_catalog.lower(service_area.state) = pg_catalog.lower(b.state)
          and pg_catalog.lower(service_area.city) = pg_catalog.lower(b.city)
          and service_area.country = 'Nigeria'
          and service_area.is_active = true
      )
      and private.timovo_service_area_dispatch_approved(
        b.city,
        b.state,
        case
          when b.service_type = 'ride'
            and pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,'')))
              in ('car','economy car','comfort car','executive car')
            then 'car_ride'
          when b.service_type = 'express'
            and pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,''))) = 'motorcycle'
            then 'motorcycle_parcel'
          else ''
        end
      )
      and not exists (
        select 1
        from public.bookings active_trip
        where active_trip.driver_id = d.id
          and active_trip.status in ('accepted','arrived','in_progress')
      )
  ) then
    raise exception 'Driver offer is no longer dispatch-ready for this booking';
  end if;

  select pg_catalog.jsonb_build_object(
    'full_name', coalesce(nullif(pg_catalog.btrim(p.full_name), ''), 'TIMOVO driver'),
    'avatar_url', p.avatar_url,
    'verified_driver', (
      d.verification_status = 'approved'
      and public.driver_has_current_license(d.id)
      and exists (
        select 1
        from public.driver_offers current_offer
        join public.vehicles v
          on v.id = current_offer.vehicle_id
         and v.driver_id = d.id
         and v.verification_status = 'approved'
         and public.vehicle_has_current_documents(v.id)
        where current_offer.booking_id = p_booking_id
          and current_offer.driver_id = d.id
          and current_offer.status = 'pending'
      )
      and private.timovo_service_area_dispatch_approved(
        b.city,
        b.state,
        case
          when b.service_type = 'ride' then 'car_ride'
          when b.service_type = 'express' then 'motorcycle_parcel'
          else ''
        end
      )
    ),
    'dispatch_ready', (
      d.verification_status = 'approved'
      and d.is_available is true
      and public.driver_has_current_license(d.id)
      and exists (
        select 1
        from public.driver_offers current_offer
        join public.vehicles v
          on v.id = current_offer.vehicle_id
         and v.driver_id = d.id
         and v.verification_status = 'approved'
         and public.vehicle_has_current_documents(v.id)
        where current_offer.booking_id = p_booking_id
          and current_offer.driver_id = d.id
          and current_offer.status = 'pending'
      )
      and exists (
        select 1
        from public.driver_presence presence
        where presence.driver_id = d.id
          and presence.updated_at >= pg_catalog.now() - interval '90 seconds'
          and presence.latitude between -90 and 90
          and presence.longitude between -180 and 180
      )
      and not exists (
        select 1
        from public.bookings active_trip
        where active_trip.driver_id = d.id
          and active_trip.status in ('accepted','arrived','in_progress')
      )
      and pg_catalog.lower(d.operating_state) = pg_catalog.lower(b.state)
      and pg_catalog.lower(d.operating_city) = pg_catalog.lower(b.city)
      and exists (
        select 1
        from public.service_cities service_area
        where pg_catalog.lower(service_area.state) = pg_catalog.lower(b.state)
          and pg_catalog.lower(service_area.city) = pg_catalog.lower(b.city)
          and service_area.country = 'Nigeria'
          and service_area.is_active = true
      )
      and private.timovo_service_area_dispatch_approved(
        b.city,
        b.state,
        case
          when b.service_type = 'ride' then 'car_ride'
          when b.service_type = 'express' then 'motorcycle_parcel'
          else ''
        end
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
      pg_catalog.round(pg_catalog.avg(tr.rating)::numeric, 2) as rating_average,
      pg_catalog.count(*)::integer as rating_count
    from public.trip_reviews tr
    where tr.reviewee_id = d.id
  ) r on true
  where d.id = p_driver_id;

  return v_result;
end;
$function$;
