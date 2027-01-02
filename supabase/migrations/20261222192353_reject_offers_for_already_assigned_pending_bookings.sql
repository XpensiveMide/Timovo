create or replace function public.validate_driver_offer()
returns trigger
language plpgsql
security definer
set search_path to ''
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
  select * into v_booking from public.bookings where id = new.booking_id for update;
  if not found then raise exception 'Booking not found'; end if;
  select * into v_driver from public.drivers where id = v_user for update;
  if not found
    or v_driver.verification_status <> 'approved'
    or v_driver.is_available is distinct from true
    or not public.driver_has_current_license(v_user)
    or lower(v_driver.operating_state) is distinct from lower(v_booking.state)
    or lower(v_driver.operating_city) is distinct from lower(v_booking.city)
  then
    raise exception 'You are not eligible to offer on this booking or are outside its active operating area';
  end if;
  if not exists (
    select 1 from public.driver_presence p
    where p.driver_id = v_user
      and p.updated_at >= pg_catalog.now() - interval '90 seconds'
      and p.latitude between -90 and 90
      and p.longitude between -180 and 180
  ) then
    raise exception 'Share a current location before sending a fare offer. Go online and refresh your location.';
  end if;
  if exists (
    select 1 from public.bookings active_trip
    where active_trip.driver_id = v_user
      and active_trip.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'Complete or cancel your active trip before sending offers for new bookings.';
  end if;
  if new.vehicle_id is null or not exists (
    select 1 from public.vehicles v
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
  if v_booking.status <> 'pending'
     or v_booking.driver_id is not null
     or v_booking.customer_id = v_user then
    raise exception 'This booking is no longer available for offers';
  end if;
  if v_booking.scheduled_at is not null and v_booking.scheduled_at < pg_catalog.now() then
    raise exception 'The scheduled pickup time has passed';
  end if;
  if v_booking.scheduled_at is not null
     and v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes' then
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

create or replace function public.validate_driver_offer_vehicle()
returns trigger
language plpgsql
security definer
set search_path to 'pg_catalog'
as $function$
declare
  v_booking public.bookings%rowtype;
begin
  select * into v_booking from public.bookings where id = new.booking_id;
  if not found or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'This booking is no longer available for a fare offer';
  end if;
  if not public.driver_has_current_license(new.driver_id) then
    raise exception 'Your driver licence is expired or awaiting review. Upload a current licence before sending offers.';
  end if;
  if new.vehicle_id is null or not exists (
    select 1 from public.vehicles v
    where v.id=new.vehicle_id
      and v.driver_id=new.driver_id
      and v.verification_status='approved'
      and public.vehicle_has_current_documents(v.id)
      and v.vehicle_type=case lower(btrim(v_booking.vehicle_type))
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
    raise exception 'Choose your own approved vehicle with current documents matching the passenger requested vehicle type';
  end if;
  return new;
end;
$function$;