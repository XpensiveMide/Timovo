
CREATE OR REPLACE FUNCTION public.driver_cancel_assigned_booking(p_booking_id uuid, p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
declare
  v_user_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_reason text := pg_catalog.btrim(coalesce(p_reason,''));
begin
  if v_user_id is null then raise exception 'Sign in to cancel this booking'; end if;
  if exists (select 1 from public.admin_users a where a.user_id=v_user_id) then
    raise exception 'Administrator accounts cannot use driver trip controls';
  end if;
  if pg_catalog.char_length(v_reason) < 5 or pg_catalog.char_length(v_reason) > 300 then
    raise exception 'Please provide a cancellation reason between 5 and 300 characters';
  end if;
  select * into v_booking from public.bookings where id=p_booking_id for update;
  if not found or v_booking.driver_id is distinct from v_user_id then
    raise exception 'This trip is not assigned to your driver account';
  end if;
  if v_booking.status not in ('accepted','arrived') then
    raise exception 'Drivers can cancel only before the trip starts';
  end if;
  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  update public.bookings set status='cancelled',cancelled_at=pg_catalog.now(),
    cancelled_by=v_user_id,cancellation_reason=v_reason where id=p_booking_id;
  update public.driver_offers set status='rejected'
    where booking_id=p_booking_id and status='pending';
  return jsonb_build_object('booking_id',p_booking_id,'status','cancelled');
end;
$function$;

CREATE OR REPLACE FUNCTION public.driver_set_availability(p_available boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog'
AS $function$
declare
  v_user_id uuid := auth.uid();
  v_available boolean;
  v_driver public.drivers%rowtype;
begin
  if v_user_id is null then raise exception 'You must be signed in.'; end if;
  if exists (select 1 from public.admin_users a where a.user_id=v_user_id) then
    raise exception 'Administrator accounts cannot use driver availability controls';
  end if;
  select * into v_driver from public.drivers where id=v_user_id for update;
  if not found or v_driver.verification_status <> 'approved' then
    raise exception 'Only approved drivers can change availability.';
  end if;
  if p_available and not public.driver_has_current_license(v_user_id) then
    raise exception 'Your driver licence has expired or needs review. Upload a current licence and wait for approval.';
  end if;
  if p_available and exists (
    select 1 from public.bookings b
    where b.driver_id=v_user_id and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'Complete or cancel your active trip before going online for new requests.';
  end if;
  if p_available and not exists (
    select 1 from public.vehicles v
    join public.service_cities s
      on lower(s.state)=lower(v_driver.operating_state)
     and lower(s.city)=lower(v_driver.operating_city)
     and s.country='Nigeria' and s.is_active=true
    where v.driver_id=v_user_id
      and v.verification_status='approved'
      and public.vehicle_has_current_documents(v.id)
      and v_driver.vehicle_arrangement in ('own_vehicle','partner_vehicle','rented_leased')
  ) then
    raise exception 'Your service area and at least one approved vehicle with current documents must be verified before going online.';
  end if;
  perform pg_catalog.set_config('timovo.driver_availability','on',true);
  update public.drivers set is_available=p_available where id=v_user_id
  returning is_available into v_available;
  return jsonb_build_object('is_available',v_available);
end;
$function$;

CREATE OR REPLACE FUNCTION public.driver_set_service_area(p_state text, p_city text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
declare
  v_user_id uuid := auth.uid();
  v_state text := nullif(trim(p_state),'');
  v_city text := nullif(trim(p_city),'');
  v_result jsonb;
begin
  if v_user_id is null then raise exception 'You must be signed in.'; end if;
  if exists (select 1 from public.admin_users a where a.user_id=v_user_id) then
    raise exception 'Administrator accounts cannot edit driver operating areas';
  end if;
  if v_state is null or v_city is null then raise exception 'Choose your operating state and city.'; end if;
  if not exists (
    select 1 from public.service_cities s
    where lower(s.state)=lower(v_state) and lower(s.city)=lower(v_city) and s.country='Nigeria'
  ) then raise exception 'Choose a valid Nigerian service location.'; end if;
  update public.drivers set operating_state=v_state,operating_city=v_city,is_available=false
  where id=v_user_id
  returning jsonb_build_object('operating_state',operating_state,'operating_city',operating_city,'is_available',is_available)
  into v_result;
  if v_result is null then raise exception 'Driver application not found.'; end if;
  return v_result;
end;
$function$;

CREATE OR REPLACE FUNCTION public.driver_set_vehicle_arrangement(p_arrangement text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog'
AS $function$
declare
  v_user_id uuid := auth.uid();
  v_result jsonb;
begin
  if v_user_id is null then raise exception 'You must be signed in.'; end if;
  if exists (select 1 from public.admin_users a where a.user_id=v_user_id) then
    raise exception 'Administrator accounts cannot edit driver vehicle arrangements';
  end if;
  if p_arrangement not in ('own_vehicle','partner_vehicle','rented_leased','no_vehicle') then
    raise exception 'Choose a valid vehicle arrangement.';
  end if;
  perform set_config('timovo.driver_availability','on',true);
  update public.drivers
     set vehicle_arrangement=p_arrangement,
         is_available=case when p_arrangement='no_vehicle' then false else is_available end
   where id=v_user_id
   returning jsonb_build_object('vehicle_arrangement',vehicle_arrangement,'is_available',is_available)
   into v_result;
  if v_result is null then raise exception 'Driver application not found.'; end if;
  return v_result;
end;
$function$;

CREATE OR REPLACE FUNCTION public.driver_update_trip_status(p_booking_id uuid, p_next_status text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
declare
  v_driver_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
begin
  if v_driver_id is null then raise exception 'Sign in as the assigned driver to update this trip'; end if;
  if exists (select 1 from public.admin_users a where a.user_id=v_driver_id) then
    raise exception 'Administrator accounts cannot update driver trip status';
  end if;
  if p_next_status is null or p_next_status not in ('arrived','in_progress','completed') then
    raise exception 'Invalid trip update';
  end if;
  select * into v_booking from public.bookings where id=p_booking_id for update;
  if not found or v_booking.driver_id is distinct from v_driver_id then
    raise exception 'This trip is not assigned to your driver account';
  end if;
  if p_next_status='arrived' and v_booking.status<>'accepted' then
    raise exception 'You can mark arrival only after the trip is accepted';
  elsif p_next_status='in_progress' and v_booking.status<>'arrived' then
    raise exception 'Mark arrival before starting the trip';
  elsif p_next_status='completed' and v_booking.status<>'in_progress' then
    raise exception 'Only an active trip can be completed';
  end if;
  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  if p_next_status='arrived' then
    update public.bookings set status='arrived',driver_arrived_at=pg_catalog.now() where id=p_booking_id;
  elsif p_next_status='in_progress' then
    update public.bookings set status='in_progress',trip_started_at=pg_catalog.now() where id=p_booking_id;
  else
    update public.bookings set status='completed',trip_completed_at=pg_catalog.now() where id=p_booking_id;
  end if;
  return jsonb_build_object('booking_id',p_booking_id,'status',p_next_status);
end;
$function$;
