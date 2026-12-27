-- Server-authoritative, idempotent passenger booking creation for rides and motorcycle parcels.
-- The client supplies a per-payload request UUID; this table binds it to one booking.
-- All passenger bookings must pass through the server-issued idempotency boundary.
drop policy if exists "Passenger accounts create their own pending bookings" on public.bookings;
revoke insert on public.bookings from authenticated;

create table if not exists public.passenger_booking_request_keys (
  customer_id uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  payload_fingerprint text not null check (payload_fingerprint ~ '^[0-9a-f]{32}$'),
  booking_id uuid references public.bookings(id) on delete restrict,
  created_at timestamptz not null default now(),
  primary key (customer_id, request_id),
  unique (booking_id)
);

alter table public.passenger_booking_request_keys enable row level security;
revoke all on public.passenger_booking_request_keys from public, anon, authenticated;

create or replace function public.customer_get_booking_request_status(p_request_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid:=auth.uid();
  v_booking_id uuid;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active' using errcode='42501';
  end if;
  if v_user is null or not exists(select 1 from public.profiles p where p.id=v_user and p.role='customer')
    or exists(select 1 from public.drivers d where d.id=v_user)
    or exists(select 1 from public.admin_users a where a.user_id=v_user) then
    raise exception 'Only passenger accounts can check their booking request' using errcode='42501';
  end if;
  if p_request_id is null then raise exception 'Booking request key is required'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user::text||':'||p_request_id::text,0));
  select r.booking_id into v_booking_id from public.passenger_booking_request_keys r
  where r.customer_id=v_user and r.request_id=p_request_id;
  return v_booking_id;
end;
$function$;

revoke all on function public.customer_get_booking_request_status(uuid) from public,anon;
grant execute on function public.customer_get_booking_request_status(uuid) to authenticated;

create or replace function public.customer_create_ride_booking(
  p_request_id uuid,
  p_pickup text,
  p_destination text,
  p_city text,
  p_state text,
  p_journey_type text,
  p_destination_city text,
  p_destination_state text,
  p_vehicle_type text,
  p_scheduled_at timestamptz,
  p_pickup_latitude double precision,
  p_pickup_longitude double precision,
  p_destination_latitude double precision,
  p_destination_longitude double precision
) returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_fingerprint text;
  v_existing public.passenger_booking_request_keys%rowtype;
  v_booking_id uuid;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active' using errcode='42501';
  end if;
  if v_user is null or not exists (
    select 1 from public.profiles p where p.id=v_user and p.role='customer'
  ) or exists(select 1 from public.drivers d where d.id=v_user)
    or exists(select 1 from public.admin_users a where a.user_id=v_user) then
    raise exception 'Only passenger accounts can create ride bookings' using errcode='42501';
  end if;
  if p_request_id is null then raise exception 'Booking request key is required'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user::text||':'||p_request_id::text,0));
  if nullif(btrim(p_pickup),'') is null or char_length(btrim(p_pickup)) not between 3 and 180
    or nullif(btrim(p_destination),'') is null or char_length(btrim(p_destination)) not between 3 and 180
    or lower(btrim(p_pickup))=lower(btrim(p_destination))
    or nullif(btrim(p_city),'') is null or nullif(btrim(p_state),'') is null then
    raise exception 'Pickup, destination and pickup area must be valid and distinct';
  end if;
  if p_journey_type is null or p_journey_type not in ('local','intercity') then raise exception 'Invalid journey type'; end if;
  if p_vehicle_type is null or p_vehicle_type not in ('Motorcycle','Economy car','Comfort car','Executive car','Van','Truck') then
    raise exception 'Choose a supported vehicle type';
  end if;
  if p_scheduled_at is not null and (p_scheduled_at < now()+interval '1 hour' or p_scheduled_at > now()+interval '30 days') then
    raise exception 'Scheduled pickup must be between one hour and 30 days ahead';
  end if;
  if (p_pickup_latitude is null) <> (p_pickup_longitude is null)
    or (p_destination_latitude is null) <> (p_destination_longitude is null) then
    raise exception 'Each map pin must include both latitude and longitude';
  end if;
  if (p_pickup_latitude is not null and (p_pickup_latitude not between -90 and 90 or p_pickup_longitude not between -180 and 180))
    or (p_destination_latitude is not null and (p_destination_latitude not between -90 and 90 or p_destination_longitude not between -180 and 180)) then
    raise exception 'Map coordinates are outside valid geographic bounds';
  end if;
  if not exists (
    select 1 from public.service_cities s
    where s.country='Nigeria' and s.is_active=true
      and lower(s.state)=lower(btrim(p_state)) and lower(s.city)=lower(btrim(p_city))
  ) then raise exception 'This pickup city is not currently enabled for TIMOVO service'; end if;

  if p_journey_type='intercity' then
    if nullif(btrim(p_destination_city),'') is null or nullif(btrim(p_destination_state),'') is null
      or (lower(btrim(p_city))=lower(btrim(p_destination_city)) and lower(btrim(p_state))=lower(btrim(p_destination_state)))
      or not exists (
        select 1 from public.service_cities s
        where s.country='Nigeria'
          and lower(s.state)=lower(btrim(p_destination_state))
          and lower(s.city)=lower(btrim(p_destination_city))
      ) then
      raise exception 'Choose a valid, different intercity destination';
    end if;
  elsif p_destination_city is not null or p_destination_state is not null then
    raise exception 'Local journeys must not include an intercity destination area';
  end if;

  v_fingerprint:=md5(jsonb_build_object(
    'service_type','ride','pickup',btrim(p_pickup),'destination',btrim(p_destination),
    'city',btrim(p_city),'state',btrim(p_state),'journey_type',p_journey_type,
    'destination_city',nullif(btrim(coalesce(p_destination_city,'')),''),
    'destination_state',nullif(btrim(coalesce(p_destination_state,'')),''),
    'vehicle_type',p_vehicle_type,'scheduled_at',p_scheduled_at,
    'pickup_latitude',p_pickup_latitude,'pickup_longitude',p_pickup_longitude,
    'destination_latitude',p_destination_latitude,'destination_longitude',p_destination_longitude
  )::text);

  insert into public.passenger_booking_request_keys(customer_id,request_id,payload_fingerprint)
  values(v_user,p_request_id,v_fingerprint)
  on conflict(customer_id,request_id) do nothing;

  if not found then
    select * into v_existing from public.passenger_booking_request_keys
    where customer_id=v_user and request_id=p_request_id
    for update;
    if v_existing.payload_fingerprint<>v_fingerprint then
      raise exception 'This request key is already linked to different booking details';
    end if;
    if v_existing.booking_id is null then
      raise exception 'This booking request is still processing; refresh My bookings before retrying';
    end if;
    return v_existing.booking_id;
  end if;

  insert into public.bookings(
    customer_id,service_type,pickup,destination,city,state,journey_type,
    destination_city,destination_state,vehicle_type,customer_offer,currency,status,
    scheduled_at,pickup_latitude,pickup_longitude,destination_latitude,destination_longitude
  ) values (
    v_user,'ride',btrim(p_pickup),btrim(p_destination),btrim(p_city),btrim(p_state),p_journey_type,
    case when p_journey_type='intercity' then btrim(p_destination_city) else null end,
    case when p_journey_type='intercity' then btrim(p_destination_state) else null end,
    p_vehicle_type,null,'NGN','pending',p_scheduled_at,
    p_pickup_latitude,p_pickup_longitude,p_destination_latitude,p_destination_longitude
  ) returning id into v_booking_id;

  update public.passenger_booking_request_keys set booking_id=v_booking_id
  where customer_id=v_user and request_id=p_request_id;
  return v_booking_id;
end;
$function$;

revoke all on function public.customer_create_ride_booking(uuid,text,text,text,text,text,text,text,text,timestamptz,double precision,double precision,double precision,double precision) from public,anon;
grant execute on function public.customer_create_ride_booking(uuid,text,text,text,text,text,text,text,text,timestamptz,double precision,double precision,double precision,double precision) to authenticated;

-- Disable the earlier non-idempotent parcel RPC for clients; new callers must use the request-key overload below.
revoke all on function public.customer_create_motorcycle_parcel_booking(text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,boolean,text,boolean,text,text) from public,anon,authenticated;

create or replace function public.customer_create_motorcycle_parcel_booking(
  p_request_id uuid,
  p_pickup text,p_destination text,p_city text,p_state text,
  p_pickup_latitude double precision,p_pickup_longitude double precision,
  p_destination_latitude double precision,p_destination_longitude double precision,
  p_scheduled_at timestamptz,p_category text,p_description text,p_weight_kg numeric,
  p_length_cm numeric,p_width_cm numeric,p_height_cm numeric,p_declared_value_ngn numeric,
  p_is_fragile boolean,p_handling_instructions text,p_restricted_items_acknowledged boolean,
  p_recipient_name text,p_recipient_phone text
) returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid:=auth.uid();
  v_fingerprint text;
  v_existing public.passenger_booking_request_keys%rowtype;
  v_booking_id uuid;
begin
  if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active' using errcode='42501'; end if;
  if v_user is null or not exists(select 1 from public.profiles p where p.id=v_user and p.role='customer')
    or exists(select 1 from public.drivers d where d.id=v_user)
    or exists(select 1 from public.admin_users a where a.user_id=v_user) then
    raise exception 'Only passenger accounts can create parcel requests' using errcode='42501';
  end if;
  if p_request_id is null then raise exception 'Booking request key is required'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user::text||':'||p_request_id::text,0));
  if nullif(btrim(p_pickup),'') is null or char_length(btrim(p_pickup)) not between 3 and 180
    or nullif(btrim(p_destination),'') is null or char_length(btrim(p_destination)) not between 3 and 180
    or lower(btrim(p_pickup))=lower(btrim(p_destination))
    or nullif(btrim(p_city),'') is null or nullif(btrim(p_state),'') is null then
    raise exception 'Pickup, destination and operating area are required and must be distinct';
  end if;
  if p_pickup_latitude is null or p_pickup_longitude is null or p_destination_latitude is null or p_destination_longitude is null
    or p_pickup_latitude not between -90 and 90 or p_destination_latitude not between -90 and 90
    or p_pickup_longitude not between -180 and 180 or p_destination_longitude not between -180 and 180 then
    raise exception 'Valid pickup and destination map pins are required for protected motorcycle delivery';
  end if;
  if p_scheduled_at is not null and (p_scheduled_at < now()+interval '1 hour' or p_scheduled_at > now()+interval '30 days') then
    raise exception 'Scheduled parcel pickup must be 1 hour to 30 days ahead';
  end if;
  if p_category is null or p_category not in ('documents','clothing','food','electronics','household','other')
    or nullif(btrim(p_description),'') is null or char_length(p_description)>300
    or p_weight_kg is null or p_weight_kg<=0 or p_weight_kg>20
    or p_length_cm is null or p_length_cm<=0 or p_length_cm>60
    or p_width_cm is null or p_width_cm<=0 or p_width_cm>60
    or p_height_cm is null or p_height_cm<=0 or p_height_cm>60
    or p_declared_value_ngn is null or p_declared_value_ngn<0 or p_declared_value_ngn>10000000
    or coalesce(p_restricted_items_acknowledged,false) is not true
    or nullif(btrim(p_recipient_name),'') is null or char_length(p_recipient_name)>80
    or p_recipient_phone is null or p_recipient_phone !~ '^([+]?[0-9][0-9 -]{8,16})
    or (p_handling_instructions is not null and char_length(p_handling_instructions)>300) then
    raise exception 'Parcel details are incomplete or outside motorcycle handling limits';
  end if;
  if not exists(select 1 from public.service_cities s where s.country='Nigeria' and s.is_active=true
    and lower(s.state)=lower(btrim(p_state)) and lower(s.city)=lower(btrim(p_city))) then
    raise exception 'This pickup city is not currently enabled for TIMOVO service';
  end if;

  v_fingerprint:=md5(jsonb_build_object(
    'service_type','express','pickup',btrim(p_pickup),'destination',btrim(p_destination),
    'city',btrim(p_city),'state',btrim(p_state),'pickup_latitude',p_pickup_latitude,
    'pickup_longitude',p_pickup_longitude,'destination_latitude',p_destination_latitude,
    'destination_longitude',p_destination_longitude,'scheduled_at',p_scheduled_at,
    'category',p_category,'description',btrim(p_description),'weight_kg',p_weight_kg,
    'length_cm',p_length_cm,'width_cm',p_width_cm,'height_cm',p_height_cm,
    'declared_value_ngn',p_declared_value_ngn,'is_fragile',coalesce(p_is_fragile,false),
    'handling_instructions',nullif(btrim(coalesce(p_handling_instructions,'')),''),
    'restricted_items_acknowledged',p_restricted_items_acknowledged,
    'recipient_name',btrim(p_recipient_name),'recipient_phone',btrim(p_recipient_phone)
  )::text);

  insert into public.passenger_booking_request_keys(customer_id,request_id,payload_fingerprint)
  values(v_user,p_request_id,v_fingerprint)
  on conflict(customer_id,request_id) do nothing;
  if not found then
    select * into v_existing from public.passenger_booking_request_keys
    where customer_id=v_user and request_id=p_request_id for update;
    if v_existing.payload_fingerprint<>v_fingerprint then
      raise exception 'This request key is already linked to different booking details';
    end if;
    if v_existing.booking_id is null then
      raise exception 'This parcel request is still processing; refresh My bookings before retrying';
    end if;
    return v_existing.booking_id;
  end if;

  insert into public.bookings(
    customer_id,service_type,pickup,destination,city,state,journey_type,vehicle_type,currency,status,
    scheduled_at,pickup_latitude,pickup_longitude,destination_latitude,destination_longitude
  ) values (
    v_user,'express',btrim(p_pickup),btrim(p_destination),btrim(p_city),btrim(p_state),'local','Motorcycle','NGN','pending',
    p_scheduled_at,p_pickup_latitude,p_pickup_longitude,p_destination_latitude,p_destination_longitude
  ) returning id into v_booking_id;
  insert into public.booking_parcel_specs(
    booking_id,customer_id,parcel_category,parcel_description,weight_kg,length_cm,width_cm,height_cm,
    declared_value_ngn,is_fragile,handling_instructions,restricted_items_acknowledged
  ) values (
    v_booking_id,v_user,p_category,btrim(p_description),p_weight_kg,p_length_cm,p_width_cm,p_height_cm,
    p_declared_value_ngn,coalesce(p_is_fragile,false),nullif(btrim(coalesce(p_handling_instructions,'')),''),true
  );
  insert into public.booking_parcel_recipient_contacts(booking_id,customer_id,recipient_name,recipient_phone)
  values(v_booking_id,v_user,btrim(p_recipient_name),btrim(p_recipient_phone));

  update public.passenger_booking_request_keys set booking_id=v_booking_id
  where customer_id=v_user and request_id=p_request_id;
  return v_booking_id;
end;
$function$;

revoke all on function public.customer_create_motorcycle_parcel_booking(uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,boolean,text,boolean,text,text) from public,anon;
grant execute on function public.customer_create_motorcycle_parcel_booking(uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,boolean,text,boolean,text,text) to authenticated;

    or (p_handling_instructions is not null and char_length(p_handling_instructions)>300) then
    raise exception 'Parcel details are incomplete or outside motorcycle handling limits';
  end if;
  if not exists(select 1 from public.service_cities s where s.country='Nigeria' and s.is_active=true
    and lower(s.state)=lower(btrim(p_state)) and lower(s.city)=lower(btrim(p_city))) then
    raise exception 'This pickup city is not currently enabled for TIMOVO service';
  end if;

  v_fingerprint:=md5(jsonb_build_object(
    'service_type','express','pickup',btrim(p_pickup),'destination',btrim(p_destination),
    'city',btrim(p_city),'state',btrim(p_state),'pickup_latitude',p_pickup_latitude,
    'pickup_longitude',p_pickup_longitude,'destination_latitude',p_destination_latitude,
    'destination_longitude',p_destination_longitude,'scheduled_at',p_scheduled_at,
    'category',p_category,'description',btrim(p_description),'weight_kg',p_weight_kg,
    'length_cm',p_length_cm,'width_cm',p_width_cm,'height_cm',p_height_cm,
    'declared_value_ngn',p_declared_value_ngn,'is_fragile',coalesce(p_is_fragile,false),
    'handling_instructions',nullif(btrim(coalesce(p_handling_instructions,'')),''),
    'restricted_items_acknowledged',p_restricted_items_acknowledged,
    'recipient_name',btrim(p_recipient_name),'recipient_phone',btrim(p_recipient_phone)
  )::text);

  insert into public.passenger_booking_request_keys(customer_id,request_id,payload_fingerprint)
  values(v_user,p_request_id,v_fingerprint)
  on conflict(customer_id,request_id) do nothing;
  if not found then
    select * into v_existing from public.passenger_booking_request_keys
    where customer_id=v_user and request_id=p_request_id for update;
    if v_existing.payload_fingerprint<>v_fingerprint then
      raise exception 'This request key is already linked to different booking details';
    end if;
    if v_existing.booking_id is null then
      raise exception 'This parcel request is still processing; refresh My bookings before retrying';
    end if;
    return v_existing.booking_id;
  end if;

  insert into public.bookings(
    customer_id,service_type,pickup,destination,city,state,journey_type,vehicle_type,currency,status,
    scheduled_at,pickup_latitude,pickup_longitude,destination_latitude,destination_longitude
  ) values (
    v_user,'express',btrim(p_pickup),btrim(p_destination),btrim(p_city),btrim(p_state),'local','Motorcycle','NGN','pending',
    p_scheduled_at,p_pickup_latitude,p_pickup_longitude,p_destination_latitude,p_destination_longitude
  ) returning id into v_booking_id;
  insert into public.booking_parcel_specs(
    booking_id,customer_id,parcel_category,parcel_description,weight_kg,length_cm,width_cm,height_cm,
    declared_value_ngn,is_fragile,handling_instructions,restricted_items_acknowledged
  ) values (
    v_booking_id,v_user,p_category,btrim(p_description),p_weight_kg,p_length_cm,p_width_cm,p_height_cm,
    p_declared_value_ngn,coalesce(p_is_fragile,false),nullif(btrim(coalesce(p_handling_instructions,'')),''),true
  );
  insert into public.booking_parcel_recipient_contacts(booking_id,customer_id,recipient_name,recipient_phone)
  values(v_booking_id,v_user,btrim(p_recipient_name),btrim(p_recipient_phone));

  update public.passenger_booking_request_keys set booking_id=v_booking_id
  where customer_id=v_user and request_id=p_request_id;
  return v_booking_id;
end;
$function$;

revoke all on function public.customer_create_motorcycle_parcel_booking(uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,boolean,text,boolean,text,text) from public,anon;
grant execute on function public.customer_create_motorcycle_parcel_booking(uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,boolean,text,boolean,text,text) to authenticated;
