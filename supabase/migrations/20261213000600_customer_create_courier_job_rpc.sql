-- TIMOVO authenticated courier request creation RPC.
-- Creates a requested job and its private contact record atomically.
-- No driver assignment, fare quote, payment or dispatch occurs here.

begin;

create or replace function public.customer_create_courier_job(p_job jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_sender_id uuid := auth.uid();
  v_job_id uuid;
  v_category text;
  v_description text;
  v_quantity integer;
  v_sender_phone text;
  v_recipient_phone text;
  v_pickup_state text;
  v_pickup_city text;
  v_pickup_address text;
  v_delivery_state text;
  v_delivery_city text;
  v_delivery_address text;
begin
  if v_sender_id is null then
    raise exception 'Sign in before requesting a courier delivery.' using errcode = '28000';
  end if;
  if p_job is null or pg_catalog.jsonb_typeof(p_job) is distinct from 'object' then
    raise exception 'Courier request details are required.' using errcode = '22023';
  end if;

  v_category := p_job->>'parcel_category';
  v_description := pg_catalog.btrim(coalesce(p_job->>'parcel_description',''));
  v_quantity := coalesce(nullif(p_job->>'quantity','')::integer,1);
  v_sender_phone := pg_catalog.btrim(coalesce(p_job->>'sender_phone',''));
  v_recipient_phone := pg_catalog.btrim(coalesce(p_job->>'recipient_phone',''));
  v_pickup_state := pg_catalog.btrim(coalesce(p_job->>'pickup_state',''));
  v_pickup_city := pg_catalog.btrim(coalesce(p_job->>'pickup_city',''));
  v_pickup_address := pg_catalog.btrim(coalesce(p_job->>'pickup_address',''));
  v_delivery_state := pg_catalog.btrim(coalesce(p_job->>'delivery_state',''));
  v_delivery_city := pg_catalog.btrim(coalesce(p_job->>'delivery_city',''));
  v_delivery_address := pg_catalog.btrim(coalesce(p_job->>'delivery_address',''));

  if v_category is null or v_category not in ('documents','small_parcel','medium_parcel','large_parcel','fragile','food','other')
    or pg_catalog.length(v_description) not between 3 and 500
    or pg_catalog.length(pg_catalog.btrim(coalesce(p_job->>'recipient_name',''))) not between 2 and 120
    or v_quantity < 1 or v_quantity > 100
    or pg_catalog.length(v_sender_phone) not between 5 and 32
    or pg_catalog.length(v_recipient_phone) not between 5 and 32
    or pg_catalog.length(v_pickup_state) not between 2 and 100
    or pg_catalog.length(v_pickup_city) not between 2 and 100
    or pg_catalog.length(v_pickup_address) not between 5 and 500
    or pg_catalog.length(v_delivery_state) not between 2 and 100
    or pg_catalog.length(v_delivery_city) not between 2 and 100
    or pg_catalog.length(v_delivery_address) not between 5 and 500 then
    raise exception 'Some courier request details are missing or invalid.' using errcode = '22023';
  end if;

  insert into public.courier_jobs (
    sender_id, parcel_category, parcel_description, quantity,
    weight_kg, length_cm, width_cm, height_cm, declared_value,
    pickup_state, pickup_city, pickup_address, pickup_instructions,
    pickup_latitude, pickup_longitude,
    recipient_name, delivery_state, delivery_city, delivery_address,
    delivery_instructions, delivery_latitude, delivery_longitude
  ) values (
    v_sender_id, v_category, v_description, v_quantity,
    nullif(p_job->>'weight_kg','')::numeric,
    nullif(p_job->>'length_cm','')::numeric,
    nullif(p_job->>'width_cm','')::numeric,
    nullif(p_job->>'height_cm','')::numeric,
    nullif(p_job->>'declared_value','')::numeric,
    v_pickup_state, v_pickup_city, v_pickup_address,
    nullif(pg_catalog.left(coalesce(p_job->>'pickup_instructions',''),1000),''),
    case when pg_catalog.jsonb_typeof(p_job->'pickup_latitude')='number' then (p_job->>'pickup_latitude')::numeric else null end,
    case when pg_catalog.jsonb_typeof(p_job->'pickup_longitude')='number' then (p_job->>'pickup_longitude')::numeric else null end,
    pg_catalog.btrim(coalesce(p_job->>'recipient_name','')),
    v_delivery_state, v_delivery_city, v_delivery_address,
    nullif(pg_catalog.left(coalesce(p_job->>'delivery_instructions',''),1000),''),
    case when pg_catalog.jsonb_typeof(p_job->'delivery_latitude')='number' then (p_job->>'delivery_latitude')::numeric else null end,
    case when pg_catalog.jsonb_typeof(p_job->'delivery_longitude')='number' then (p_job->>'delivery_longitude')::numeric else null end
  )
  returning id into v_job_id;

  insert into public.courier_job_contacts (
    job_id, sender_phone, recipient_phone,
    sender_contact_note, recipient_contact_note
  ) values (
    v_job_id, v_sender_phone, v_recipient_phone,
    nullif(pg_catalog.left(coalesce(p_job->>'sender_contact_note',''),500),''),
    nullif(pg_catalog.left(coalesce(p_job->>'recipient_contact_note',''),500),'')
  );

  insert into public.courier_job_events(job_id,actor_id,event_type,public_note)
  values (v_job_id,v_sender_id,'created','Courier delivery request submitted.');

  return v_job_id;
end;
$function$;

revoke all on function public.customer_create_courier_job(jsonb) from public, anon;
grant execute on function public.customer_create_courier_job(jsonb) to authenticated;

comment on function public.customer_create_courier_job(jsonb) is
  'Creates a courier request and private sender/recipient contact record atomically. Does not quote, assign, dispatch or charge.';

commit;
