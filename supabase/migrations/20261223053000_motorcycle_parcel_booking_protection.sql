alter table public.vehicle_cost_profiles
  add column if not exists parcel_handling_minutes numeric(6,2) not null default 0
  check (parcel_handling_minutes >= 0 and parcel_handling_minutes <= 120);

create table if not exists public.booking_parcel_specs (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null unique references public.bookings(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete restrict,
  parcel_category text not null check (parcel_category in ('documents','clothing','food','electronics','household','other')),
  parcel_description text not null check (char_length(btrim(parcel_description)) between 5 and 300),
  weight_kg numeric(6,2) not null check (weight_kg > 0 and weight_kg <= 20),
  length_cm numeric(6,2) not null check (length_cm > 0 and length_cm <= 60),
  width_cm numeric(6,2) not null check (width_cm > 0 and width_cm <= 60),
  height_cm numeric(6,2) not null check (height_cm > 0 and height_cm <= 60),
  declared_value_ngn numeric(14,2) not null check (declared_value_ngn >= 0 and declared_value_ngn <= 10000000),
  is_fragile boolean not null default false,
  handling_instructions text check (handling_instructions is null or char_length(handling_instructions) <= 300),
  restricted_items_acknowledged boolean not null check (restricted_items_acknowledged = true),
  created_at timestamptz not null default now()
);
create index if not exists booking_parcel_specs_customer_idx on public.booking_parcel_specs(customer_id,created_at desc);

create table if not exists public.booking_parcel_recipient_contacts (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null unique references public.bookings(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete restrict,
  recipient_name text not null check (char_length(btrim(recipient_name)) between 2 and 80),
  recipient_phone text not null check (recipient_phone ~ '^([+]?[0-9][0-9 -]{8,16})$'),
  created_at timestamptz not null default now()
);

alter table public.booking_parcel_specs enable row level security;
alter table public.booking_parcel_recipient_contacts enable row level security;
revoke all on public.booking_parcel_specs, public.booking_parcel_recipient_contacts from public, anon;
revoke insert, update, delete on public.booking_parcel_specs, public.booking_parcel_recipient_contacts from authenticated;
grant select on public.booking_parcel_specs, public.booking_parcel_recipient_contacts to authenticated;

drop policy if exists parcel_specs_visible_to_customer_or_eligible_driver on public.booking_parcel_specs;
create policy parcel_specs_visible_to_customer_or_eligible_driver on public.booking_parcel_specs
for select to authenticated using (
  private.timovo_session_is_active() and (
    customer_id = (select auth.uid()) or
    exists (select 1 from public.bookings b where b.id=booking_id and b.driver_id=(select auth.uid())) or
    exists (
      select 1 from public.bookings b join public.drivers d on d.id=(select auth.uid())
      where b.id=booking_id and b.status='pending' and b.driver_id is null
        and d.verification_status='approved' and d.is_available=true
        and lower(d.operating_state)=lower(b.state) and lower(d.operating_city)=lower(b.city)
    )
  )
);

drop policy if exists parcel_recipient_visible_to_customer_or_assigned_driver on public.booking_parcel_recipient_contacts;
create policy parcel_recipient_visible_to_customer_or_assigned_driver on public.booking_parcel_recipient_contacts
for select to authenticated using (
  private.timovo_session_is_active() and (
    customer_id=(select auth.uid()) or
    exists (select 1 from public.bookings b where b.id=booking_id and b.driver_id=(select auth.uid()) and b.status in ('accepted','arrived','in_progress','completed'))
  )
);

create or replace function public.customer_create_motorcycle_parcel_booking(
  p_pickup text,p_destination text,p_city text,p_state text,
  p_pickup_latitude double precision,p_pickup_longitude double precision,
  p_destination_latitude double precision,p_destination_longitude double precision,
  p_scheduled_at timestamptz,p_category text,p_description text,p_weight_kg numeric,
  p_length_cm numeric,p_width_cm numeric,p_height_cm numeric,p_declared_value_ngn numeric,
  p_is_fragile boolean,p_handling_instructions text,p_restricted_items_acknowledged boolean,
  p_recipient_name text,p_recipient_phone text
) returns uuid
language plpgsql security definer set search_path=''
as $function$
declare v_user uuid:=auth.uid(); v_booking_id uuid;
begin
  if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active' using errcode='42501'; end if;
  if v_user is null or exists(select 1 from public.drivers d where d.id=v_user) or exists(select 1 from public.admin_users a where a.user_id=v_user) then
    raise exception 'Only passenger accounts can create parcel requests' using errcode='42501';
  end if;
  if nullif(btrim(p_pickup),'') is null or char_length(p_pickup)>180 or nullif(btrim(p_destination),'') is null or char_length(p_destination)>180
     or nullif(btrim(p_city),'') is null or nullif(btrim(p_state),'') is null then raise exception 'Pickup, destination and operating area are required'; end if;
  if p_pickup_latitude is null or p_pickup_longitude is null or p_destination_latitude is null or p_destination_longitude is null
     or p_pickup_latitude not between -90 and 90 or p_destination_latitude not between -90 and 90
     or p_pickup_longitude not between -180 and 180 or p_destination_longitude not between -180 and 180 then
    raise exception 'Valid pickup and destination map pins are required for protected motorcycle delivery';
  end if;
  if p_scheduled_at is not null and (p_scheduled_at < now()+interval '1 hour' or p_scheduled_at > now()+interval '30 days') then raise exception 'Scheduled parcel pickup must be 1 hour to 30 days ahead'; end if;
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
  if not exists(select 1 from public.service_cities s where s.country='Nigeria' and s.is_active=true and lower(s.state)=lower(p_state) and lower(s.city)=lower(p_city)) then
    raise exception 'This city is not currently enabled for TIMOVO service';
  end if;
  insert into public.bookings(customer_id,service_type,pickup,destination,city,state,journey_type,vehicle_type,currency,status,scheduled_at,pickup_latitude,pickup_longitude,destination_latitude,destination_longitude)
  values(v_user,'express',btrim(p_pickup),btrim(p_destination),btrim(p_city),btrim(p_state),'local','Motorcycle','NGN','pending',p_scheduled_at,p_pickup_latitude,p_pickup_longitude,p_destination_latitude,p_destination_longitude)
  returning id into v_booking_id;
  insert into public.booking_parcel_specs(booking_id,customer_id,parcel_category,parcel_description,weight_kg,length_cm,width_cm,height_cm,declared_value_ngn,is_fragile,handling_instructions,restricted_items_acknowledged)
  values(v_booking_id,v_user,p_category,btrim(p_description),p_weight_kg,p_length_cm,p_width_cm,p_height_cm,p_declared_value_ngn,coalesce(p_is_fragile,false),nullif(btrim(coalesce(p_handling_instructions,'')),''),true);
  insert into public.booking_parcel_recipient_contacts(booking_id,customer_id,recipient_name,recipient_phone)
  values(v_booking_id,v_user,btrim(p_recipient_name),btrim(p_recipient_phone));
  return v_booking_id;
end;
$function$;

revoke all on function public.customer_create_motorcycle_parcel_booking(text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,boolean,text,boolean,text,text) from public,anon;
grant execute on function public.customer_create_motorcycle_parcel_booking(text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,boolean,text,boolean,text,text) to authenticated;
