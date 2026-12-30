-- Do not send a new-booking dispatch notification to drivers in a city/service
-- that has not passed the full compliance readiness gate. This mirrors the offer
-- and assignment guards so notifications cannot imply dispatch is available.
create or replace function public.notify_dispatch_ready_drivers_of_new_booking()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_vehicle_category text;
  v_service_mode text;
begin
  if new.service_type='ride'
     and lower(btrim(coalesce(new.vehicle_type,''))) in ('car','economy car','comfort car','executive car') then
    v_vehicle_category := 'car';
    v_service_mode := 'car_ride';
  elsif new.service_type='express'
     and lower(btrim(coalesce(new.vehicle_type,'')))='motorcycle' then
    v_vehicle_category := 'motorcycle';
    v_service_mode := 'motorcycle_parcel';
  else
    return new;
  end if;

  if new.status is distinct from 'pending'
     or new.customer_id is null
     or new.state is null
     or new.city is null then
    return new;
  end if;

  if not private.timovo_service_area_dispatch_approved(
    new.city,new.state,v_service_mode
  ) then
    return new;
  end if;

  if not exists (
    select 1 from public.service_cities sc
    where sc.country='Nigeria'
      and sc.is_active=true
      and lower(btrim(sc.state))=lower(btrim(new.state))
      and lower(btrim(sc.city))=lower(btrim(new.city))
  ) then
    return new;
  end if;

  if new.scheduled_at is not null
     and (new.scheduled_at < pg_catalog.now()
       or new.scheduled_at > pg_catalog.now()+interval '30 minutes') then
    return new;
  end if;

  begin
    insert into public.notifications(user_id,booking_id,notification_type,title,body)
    select distinct d.id,new.id,'driver_new_booking_request','New trip request in your area',
    'A passenger has requested a '||v_vehicle_category||' in '||new.city||', '||new.state||'. Open Available booking requests to review the journey and send a fare offer.'
  from public.drivers d
  join public.driver_presence dp
    on dp.driver_id=d.id
   and dp.updated_at>=pg_catalog.now()-interval '90 seconds'
   and dp.latitude between -90 and 90
   and dp.longitude between -180 and 180
  where d.verification_status='approved'
    and d.is_available is true
    and public.driver_has_current_license(d.id)
    and lower(btrim(d.operating_state))=lower(btrim(new.state))
    and lower(btrim(d.operating_city))=lower(btrim(new.city))
    and exists (
      select 1 from public.vehicles v
      where v.driver_id=d.id
        and lower(btrim(v.vehicle_type))=v_vehicle_category
        and v.verification_status='approved'
        and public.vehicle_has_current_documents(v.id)
    )
    and not exists (
      select 1 from public.bookings active_trip
      where active_trip.driver_id=d.id
        and active_trip.status in ('accepted','arrived','in_progress')
    )
      and d.id<>new.customer_id;
  exception when others then
    raise warning 'TIMOVO driver booking notifications could not be saved for booking %',new.id;
  end;

  return new;
end;
$function$;

revoke all on function public.notify_dispatch_ready_drivers_of_new_booking()
  from public;

do $revoke_optional_roles$
begin
  if exists (select 1 from pg_catalog.pg_roles where rolname='anon') then
    execute 'revoke all on function public.notify_dispatch_ready_drivers_of_new_booking() from anon';
  end if;
  if exists (select 1 from pg_catalog.pg_roles where rolname='authenticated') then
    execute 'revoke all on function public.notify_dispatch_ready_drivers_of_new_booking() from authenticated';
  end if;
end;
$revoke_optional_roles$;
