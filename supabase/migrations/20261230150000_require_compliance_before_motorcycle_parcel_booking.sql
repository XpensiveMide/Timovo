-- Do not accept motorcycle parcel requests in a city/service mode
-- until all eight documented service-area compliance checks are approved
-- or explicitly marked not_required with supporting notes.
create or replace function public.customer_create_motorcycle_parcel_booking(
  p_pickup text,
  p_destination text,
  p_city text,
  p_state text,
  p_pickup_latitude double precision,
  p_pickup_longitude double precision,
  p_destination_latitude double precision,
  p_destination_longitude double precision,
  p_scheduled_at timestamp with time zone,
  p_category text,
  p_description text,
  p_weight_kg numeric,
  p_length_cm numeric,
  p_width_cm numeric,
  p_height_cm numeric,
  p_declared_value_ngn numeric,
  p_is_fragile boolean,
  p_handling_instructions text,
  p_restricted_items_acknowledged boolean,
  p_recipient_name text,
  p_recipient_phone text
)
returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := auth.uid();
  v_booking_id uuid;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active' using errcode='42501';
  end if;

  if v_user is null
     or exists(select 1 from public.drivers d where d.id=v_user)
     or exists(select 1 from public.admin_users a where a.user_id=v_user) then
    raise exception 'Only passenger accounts can create parcel requests' using errcode='42501';
  end if;

  if nullif(btrim(p_pickup),'') is null or char_length(p_pickup)>180
     or nullif(btrim(p_destination),'') is null or char_length(p_destination)>180
     or nullif(btrim(p_city),'') is null or nullif(btrim(p_state),'') is null then
    raise exception 'Pickup, destination and operating area are required';
  end if;

  if p_pickup_latitude is null or p_pickup_longitude is null
     or p_destination_latitude is null or p_destination_longitude is null
     or p_pickup_latitude not between -90 and 90
     or p_destination_latitude not between -90 and 90
     or p_pickup_longitude not between -180 and 180
     or p_destination_longitude not between -180 and 180 then
    raise exception 'Valid pickup and destination map pins are required for protected motorcycle delivery';
  end if;

  if p_scheduled_at is not null
     and (p_scheduled_at < now()+interval '1 hour'
       or p_scheduled_at > now()+interval '30 days') then
    raise exception 'Scheduled parcel pickup must be 1 hour to 30 days ahead';
  end if;

  if p_category not in ('documents','clothing','food','electronics','household','other')
     or nullif(btrim(p_description),'') is null or char_length(p_description)>300
     or p_weight_kg is null or p_weight_kg<=0 or p_weight_kg>20
     or p_length_cm is null or p_length_cm<=0 or p_length_cm>60
     or p_width_cm is null or p_width_cm<=0 or p_width_cm>60
     or p_height_cm is null or p_height_cm<=0 or p_height_cm>60
     or p_declared_value_ngn is null or p_declared_value_ngn<0 or p_declared_value_ngn>10000000
     or coalesce(p_restricted_items_acknowledged,false) is not true
     or nullif(btrim(p_recipient_name),'') is null or char_length(p_recipient_name)>80
     or p_recipient_phone !~ '^([+]?[0-9][0-9 -]{8,16})$'
     or (p_handling_instructions is not null and char_length(p_handling_instructions)>300) then
    raise exception 'Parcel details are incomplete or outside motorcycle handling limits';
  end if;

  if not exists(
    select 1 from public.service_cities s
    where s.country='Nigeria' and s.is_active=true
      and lower(s.state)=lower(p_state) and lower(s.city)=lower(p_city)
  ) then
    raise exception 'This city is not currently enabled for TIMOVO service';
  end if;

  if not private.timovo_service_area_dispatch_approved(p_city,p_state,'motorcycle_parcel') then
    raise exception 'Motorcycle parcel delivery is not enabled in this city until all local compliance checks are approved.';
  end if;

  insert into public.bookings(
    customer_id,service_type,pickup,destination,city,state,journey_type,
    vehicle_type,currency,status,scheduled_at,pickup_latitude,pickup_longitude,
    destination_latitude,destination_longitude
  )
  values(
    v_user,'express',btrim(p_pickup),btrim(p_destination),btrim(p_city),btrim(p_state),
    'local','Motorcycle','NGN','pending',p_scheduled_at,p_pickup_latitude,p_pickup_longitude,
    p_destination_latitude,p_destination_longitude
  )
  returning id into v_booking_id;

  insert into public.booking_parcel_specs(
    booking_id,customer_id,parcel_category,parcel_description,weight_kg,length_cm,
    width_cm,height_cm,declared_value_ngn,is_fragile,handling_instructions,
    restricted_items_acknowledged
  )
  values(
    v_booking_id,v_user,p_category,btrim(p_description),p_weight_kg,p_length_cm,
    p_width_cm,p_height_cm,p_declared_value_ngn,coalesce(p_is_fragile,false),
    nullif(btrim(coalesce(p_handling_instructions,'')),''),true
  );

  insert into public.booking_parcel_recipient_contacts(
    booking_id,customer_id,recipient_name,recipient_phone
  )
  values(v_booking_id,v_user,btrim(p_recipient_name),btrim(p_recipient_phone));

  return v_booking_id;
end;
$function$;
