-- TIMOVO courier driver offers and sender-controlled fare negotiation.
-- Drivers publish a fare and private minimum; senders can counter once.
-- Acceptance assigns a driver atomically. No silent dispatch or payment.

begin;

create table if not exists public.courier_driver_offers (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null references public.courier_jobs(id) on delete cascade,
  driver_id uuid not null references public.drivers(id) on delete restrict,
  vehicle_id uuid not null references public.vehicles(id) on delete restrict,
  offered_fare numeric(12,2) not null check (offered_fare >= 100),
  passenger_counter_fare numeric(12,2) check (passenger_counter_fare is null or passenger_counter_fare >= 100),
  driver_counter_fare numeric(12,2) check (driver_counter_fare is null or driver_counter_fare >= 100),
  status text not null default 'pending' check (status in ('pending','accepted','declined','withdrawn','expired','superseded')),
  negotiation_status text not null default 'none'
    check (negotiation_status in ('none','countered','driver_countered','driver_counter_declined','accepted','rejected')),
  created_at timestamptz not null default pg_catalog.now(),
  updated_at timestamptz not null default pg_catalog.now(),
  unique(job_id,driver_id)
);

create index if not exists courier_driver_offers_job_created_idx
  on public.courier_driver_offers(job_id,created_at desc);
create index if not exists courier_driver_offers_driver_status_idx
  on public.courier_driver_offers(driver_id,status,created_at desc);

create table if not exists public.courier_offer_private_terms (
  offer_id uuid primary key references public.courier_driver_offers(id) on delete cascade,
  driver_id uuid not null references public.drivers(id) on delete cascade,
  minimum_fare numeric(12,2) not null check (minimum_fare >= 100),
  created_at timestamptz not null default pg_catalog.now()
);

alter table public.courier_driver_offers enable row level security;
alter table public.courier_offer_private_terms enable row level security;
revoke all on public.courier_driver_offers from public,anon,authenticated;
revoke all on public.courier_offer_private_terms from public,anon,authenticated;
grant select on public.courier_driver_offers to authenticated;
drop policy if exists "Courier participants read offers" on public.courier_driver_offers;
create policy "Courier participants read offers"
on public.courier_driver_offers for select to authenticated
using (
  driver_id=(select auth.uid())
  or exists (
    select 1 from public.courier_jobs j
    where j.id=courier_driver_offers.job_id
      and j.sender_id=(select auth.uid())
  )
);
grant select on public.courier_offer_private_terms to authenticated;
drop policy if exists "Drivers read own courier minimum" on public.courier_offer_private_terms;
create policy "Drivers read own courier minimum"
on public.courier_offer_private_terms for select to authenticated
using (driver_id=(select auth.uid()));

create or replace function public.driver_submit_courier_offer(
  p_job_id uuid,p_offered_fare numeric,p_minimum_fare numeric,p_vehicle_id uuid
)
returns uuid
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_driver_id uuid:=auth.uid();
  v_job public.courier_jobs%rowtype;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_offer_id uuid;
begin
  if v_driver_id is null then raise exception 'Sign in as a driver'; end if;
  if p_offered_fare is null or p_minimum_fare is null or p_minimum_fare<100
    or p_offered_fare<p_minimum_fare then
    raise exception 'Enter a valid offer and private minimum fare';
  end if;
  select * into v_job from public.courier_jobs where id=p_job_id for update;
  if v_job.status not in ('requested','offered') or v_job.assigned_driver_id is not null then
    raise exception 'This courier request is no longer accepting offers';
  end if;
  select * into v_driver from public.drivers where id=v_driver_id for update;
  if not found or v_driver.verification_status<>'approved'
    or v_driver.is_available is distinct from true
    or lower(v_driver.operating_state) is distinct from lower(v_job.pickup_state)
    or lower(v_driver.operating_city) is distinct from lower(v_job.pickup_city)
    or not public.driver_has_current_license(v_driver_id)
    or not exists (
      select 1 from public.service_cities s
      where lower(s.state)=lower(v_job.pickup_state)
        and lower(s.city)=lower(v_job.pickup_city)
        and s.country='Nigeria' and s.is_active=true
    ) then
    raise exception 'You are not currently approved and available for this pickup area';
  end if;
  select * into v_vehicle from public.vehicles v
  where v.id=p_vehicle_id and v.driver_id=v_driver_id
    and v.verification_status='approved'
    and public.vehicle_has_current_documents(v.id)
    and v.vehicle_type in ('motorcycle','car','van','truck')
  for share;
  if not found then raise exception 'Choose an approved vehicle with current required documents'; end if;

  insert into public.courier_driver_offers(job_id,driver_id,vehicle_id,offered_fare)
  values(p_job_id,v_driver_id,p_vehicle_id,p_offered_fare)
  returning id into v_offer_id;
  insert into public.courier_offer_private_terms(offer_id,driver_id,minimum_fare)
  values(v_offer_id,v_driver_id,p_minimum_fare);
  update public.courier_jobs set status='offered',updated_at=pg_catalog.now() where id=p_job_id and status='requested';
  insert into public.courier_job_events(job_id,actor_id,event_type,public_note)
  values(p_job_id,v_driver_id,'offer_sent','A driver submitted a courier fare offer.');
  return v_offer_id;
end;
$function$;

create or replace function public.sender_counter_courier_offer(p_offer_id uuid,p_counter_fare numeric)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_sender_id uuid:=auth.uid();
  v_job public.courier_jobs%rowtype;
  v_offer public.courier_driver_offers%rowtype;
begin
  if v_sender_id is null then raise exception 'Sign in as the sender'; end if;
  if p_counter_fare is null or p_counter_fare<100 then raise exception 'Enter a valid counteroffer'; end if;
  select j.* into v_job from public.courier_jobs j
  join public.courier_driver_offers o on o.job_id=j.id
  where o.id=p_offer_id for update of j;
  if v_job.status not in ('requested','offered') or v_job.assigned_driver_id is not null then
    raise exception 'This courier request is no longer available';
  end if;
  select * into v_offer from public.courier_driver_offers where id=p_offer_id for update;
  if not found or v_offer.status<>'pending' or v_offer.negotiation_status<>'none' then
    raise exception 'This offer can no longer be negotiated';
  end if;
  if p_counter_fare>=v_offer.offered_fare then
    raise exception 'Accept the driver offer instead of sending a higher counteroffer';
  end if;
  update public.courier_driver_offers
  set passenger_counter_fare=p_counter_fare,negotiation_status='countered',updated_at=pg_catalog.now()
  where id=p_offer_id;
  return pg_catalog.jsonb_build_object('offer_id',p_offer_id,'negotiation_status','countered');
end;
$function$;

create or replace function public.driver_respond_to_courier_counter(p_offer_id uuid,p_accept boolean)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_driver_id uuid:=auth.uid();
  v_offer public.courier_driver_offers%rowtype;
  v_job public.courier_jobs%rowtype;
  v_job_id uuid;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_minimum numeric;
begin
  if v_driver_id is null then raise exception 'Sign in as the assigned driver'; end if;
  if p_accept is null then raise exception 'Choose whether to accept or decline the counteroffer'; end if;
  select job_id into v_job_id from public.courier_driver_offers where id=p_offer_id and driver_id=v_driver_id;
  if not found then raise exception 'There is no active sender counteroffer for this driver'; end if;
  select * into v_job from public.courier_jobs where id=v_job_id for update;
  if not found then raise exception 'This courier request is no longer available'; end if;
  select * into v_offer from public.courier_driver_offers
  where id=p_offer_id and driver_id=v_driver_id and job_id=v_job_id for update;
  if not found or v_offer.status<>'pending' or v_offer.negotiation_status<>'countered'
    or v_offer.passenger_counter_fare is null then
    raise exception 'There is no active sender counteroffer for this driver';
  end if;
  if v_job.status not in ('requested','offered') or v_job.assigned_driver_id is not null then
    raise exception 'This courier request is no longer available';
  end if;
  if not p_accept then
    update public.courier_driver_offers set status='declined',negotiation_status='rejected',updated_at=pg_catalog.now()
    where id=p_offer_id;
    insert into public.courier_job_events(job_id,actor_id,event_type,public_note)
    values(v_job.id,v_driver_id,'offer_declined','A driver declined a courier counteroffer.');
    return pg_catalog.jsonb_build_object('offer_id',p_offer_id,'negotiation_status','rejected');
  end if;
  select minimum_fare into v_minimum from public.courier_offer_private_terms
  where offer_id=p_offer_id and driver_id=v_driver_id;
  if v_minimum is null or v_offer.passenger_counter_fare<v_minimum then
    raise exception 'This counteroffer is below your private minimum fare';
  end if;
  select * into v_driver from public.drivers where id=v_driver_id for update;
  if not found or v_driver.verification_status<>'approved'
    or v_driver.is_available is distinct from true
    or lower(v_driver.operating_state) is distinct from lower(v_job.pickup_state)
    or lower(v_driver.operating_city) is distinct from lower(v_job.pickup_city)
    or not public.driver_has_current_license(v_driver_id)
    or not exists(select 1 from public.service_cities s where lower(s.state)=lower(v_job.pickup_state) and lower(s.city)=lower(v_job.pickup_city) and s.country='Nigeria' and s.is_active=true) then
    raise exception 'You are no longer eligible to accept this courier request';
  end if;
  select * into v_vehicle from public.vehicles v
  where v.id=v_offer.vehicle_id and v.driver_id=v_driver_id
    and v.verification_status='approved' and public.vehicle_has_current_documents(v.id)
  for share;
  if not found then raise exception 'Your courier vehicle is no longer eligible'; end if;
  update public.courier_driver_offers
  set status='accepted',negotiation_status='accepted',updated_at=pg_catalog.now()
  where id=p_offer_id;
  update public.courier_jobs
  set assigned_driver_id=v_driver_id,agreed_fare=v_offer.passenger_counter_fare,status='assigned',updated_at=pg_catalog.now()
  where id=v_job.id and assigned_driver_id is null and status in ('requested','offered');
  if not found then raise exception 'Another driver has already been assigned'; end if;
  update public.courier_driver_offers
  set status='superseded',updated_at=pg_catalog.now()
  where job_id=v_job.id and id<>p_offer_id and status='pending';
  update public.drivers set is_available=false where id=v_driver_id;
  insert into public.courier_job_events(job_id,actor_id,event_type,public_note)
  values(v_job.id,v_driver_id,'driver_assigned','A driver accepted the courier fare and was assigned.');
  return pg_catalog.jsonb_build_object('job_id',v_job.id,'offer_id',p_offer_id,'status','assigned','agreed_fare',v_offer.passenger_counter_fare,'currency','NGN');
end;
$function$;

create or replace function public.sender_accept_courier_offer(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_sender_id uuid:=auth.uid();
  v_offer public.courier_driver_offers%rowtype;
  v_job public.courier_jobs%rowtype;
  v_job_id uuid;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_fare numeric;
begin
  if v_sender_id is null then raise exception 'Sign in as the sender'; end if;
  select job_id into v_job_id from public.courier_driver_offers where id=p_offer_id;
  if not found then raise exception 'This courier offer is no longer available'; end if;
  select * into v_job from public.courier_jobs where id=v_job_id for update;
  if not found or v_job.sender_id is distinct from v_sender_id then raise exception 'This courier request does not belong to your account'; end if;
  select * into v_offer from public.courier_driver_offers where id=p_offer_id and job_id=v_job_id for update;
  if not found or v_offer.status<>'pending' then raise exception 'This courier offer is no longer available'; end if;
  if not found or v_job.sender_id is distinct from v_sender_id
    or v_job.status not in ('requested','offered') or v_job.assigned_driver_id is not null then
    raise exception 'This courier request is no longer available';
  end if;
  if v_offer.negotiation_status='driver_countered' then
    if v_offer.driver_counter_fare is null then raise exception 'The revised fare is unavailable'; end if;
    v_fare:=v_offer.driver_counter_fare;
  elsif v_offer.negotiation_status in ('none','countered','driver_counter_declined','rejected') then
    v_fare:=v_offer.offered_fare;
  else
    raise exception 'Resolve the active counteroffer before accepting';
  end if;
  select * into v_driver from public.drivers where id=v_offer.driver_id for update;
  if not found or v_driver.verification_status<>'approved'
    or v_driver.is_available is distinct from true
    or lower(v_driver.operating_state) is distinct from lower(v_job.pickup_state)
    or lower(v_driver.operating_city) is distinct from lower(v_job.pickup_city)
    or not public.driver_has_current_license(v_offer.driver_id)
    or not exists(select 1 from public.service_cities s where lower(s.state)=lower(v_job.pickup_state) and lower(s.city)=lower(v_job.pickup_city) and s.country='Nigeria' and s.is_active=true) then
    raise exception 'This driver is no longer eligible for the courier request';
  end if;
  select * into v_vehicle from public.vehicles v
  where v.id=v_offer.vehicle_id and v.driver_id=v_offer.driver_id
    and v.verification_status='approved' and public.vehicle_has_current_documents(v.id)
  for share;
  if not found then raise exception 'This courier vehicle is no longer eligible'; end if;

  update public.courier_jobs set assigned_driver_id=v_offer.driver_id,agreed_fare=v_fare,status='assigned',updated_at=pg_catalog.now()
  where id=v_job.id and assigned_driver_id is null and status in ('requested','offered');
  if not found then raise exception 'Another driver has already been assigned'; end if;
  update public.courier_driver_offers
  set status=case when id=p_offer_id then 'accepted' else 'superseded' end,
      negotiation_status=case when id=p_offer_id then 'accepted' else negotiation_status end,
      updated_at=pg_catalog.now()
  where job_id=v_job.id and status='pending';
  update public.drivers set is_available=false where id=v_offer.driver_id;
  insert into public.courier_job_events(job_id,actor_id,event_type,public_note)
  values(v_job.id,v_sender_id,'driver_assigned','Sender accepted a driver fare offer.');
  return pg_catalog.jsonb_build_object('job_id',v_job.id,'offer_id',p_offer_id,'status','assigned','agreed_fare',v_fare,'currency','NGN');
end;
$function$;

create or replace function public.driver_counter_sender_courier_offer(p_offer_id uuid,p_counter_fare numeric)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_driver_id uuid:=auth.uid();
  v_offer public.courier_driver_offers%rowtype;
  v_job public.courier_jobs%rowtype;
  v_job_id uuid;
  v_minimum numeric;
begin
  if v_driver_id is null or p_counter_fare is null or p_counter_fare<100 then
    raise exception 'Enter a valid revised fare';
  end if;
  select job_id into v_job_id from public.courier_driver_offers where id=p_offer_id and driver_id=v_driver_id;
  if not found then raise exception 'There is no active sender counteroffer to revise'; end if;
  select * into v_job from public.courier_jobs where id=v_job_id for update;
  if not found then raise exception 'This courier request is no longer available'; end if;
  select * into v_offer from public.courier_driver_offers
  where id=p_offer_id and driver_id=v_driver_id and job_id=v_job_id for update;
  if not found or v_offer.status<>'pending' or v_offer.negotiation_status<>'countered' then
    raise exception 'There is no active sender counteroffer to revise';
  end if;
  if not found or v_job.status not in ('requested','offered') or v_job.assigned_driver_id is not null then
    raise exception 'This courier request is no longer available';
  end if;
  select minimum_fare into v_minimum from public.courier_offer_private_terms
  where offer_id=p_offer_id and driver_id=v_driver_id;
  if v_minimum is null or p_counter_fare<v_minimum
    or p_counter_fare<=v_offer.passenger_counter_fare or p_counter_fare>=v_offer.offered_fare then
    raise exception 'Your revised fare must be above the sender offer, below your original fare and meet your private minimum';
  end if;
  update public.courier_driver_offers
  set driver_counter_fare=p_counter_fare,negotiation_status='driver_countered',updated_at=pg_catalog.now()
  where id=p_offer_id;
  return pg_catalog.jsonb_build_object('offer_id',p_offer_id,'negotiation_status','driver_countered');
end;
$function$;


-- Safe courier opportunity feed: only coarse route/parcel information is returned.
-- Exact pickup/delivery addresses and all contact details remain hidden until assignment.
create or replace function public.driver_list_courier_requests(p_limit integer default 30)
returns table (
  job_id uuid,
  parcel_category text,
  parcel_description text,
  quantity integer,
  weight_kg numeric,
  length_cm numeric,
  width_cm numeric,
  height_cm numeric,
  pickup_state text,
  pickup_city text,
  delivery_state text,
  delivery_city text,
  created_at timestamptz
)
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_driver_id uuid:=auth.uid();
  v_driver public.drivers%rowtype;
begin
  if v_driver_id is null then raise exception 'Sign in as a driver'; end if;
  select * into v_driver from public.drivers where id=v_driver_id;
  if not found or v_driver.verification_status<>'approved'
    or v_driver.is_available is distinct from true
    or not public.driver_has_current_license(v_driver_id) then
    raise exception 'Only approved, available drivers with a current licence can view courier requests';
  end if;
  return query
  select j.id,j.parcel_category,j.parcel_description,j.quantity,j.weight_kg,
    j.length_cm,j.width_cm,j.height_cm,j.pickup_state,j.pickup_city,
    j.delivery_state,j.delivery_city,j.created_at
  from public.courier_jobs j
  where j.assigned_driver_id is null
    and j.status in ('requested','offered')
    and lower(j.pickup_state)=lower(v_driver.operating_state)
    and lower(j.pickup_city)=lower(v_driver.operating_city)
    and exists (
      select 1 from public.service_cities s
      where lower(s.state)=lower(j.pickup_state)
        and lower(s.city)=lower(j.pickup_city)
        and s.country='Nigeria' and s.is_active=true
    )
  order by j.created_at desc
  limit greatest(1,least(coalesce(p_limit,30),50));
end;
$function$;

revoke all on function public.driver_list_courier_requests(integer) from public,anon;
grant execute on function public.driver_list_courier_requests(integer) to authenticated;
comment on function public.driver_list_courier_requests(integer) is
  'Lists coarse courier opportunities for an approved available driver in their active pickup city; never returns exact addresses or contact details.';


-- Sender-only offer summary. Reveals approved driver and vehicle identity to
-- the sender of this specific job, but never the driver's phone or private minimum.
create or replace function public.sender_list_courier_offers(p_job_id uuid)
returns table (
  offer_id uuid,
  offered_fare numeric,
  passenger_counter_fare numeric,
  driver_counter_fare numeric,
  offer_status text,
  negotiation_status text,
  driver_name text,
  vehicle_type text,
  vehicle_make text,
  vehicle_model text,
  vehicle_color text,
  vehicle_plate text
)
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_sender_id uuid:=auth.uid();
begin
  if v_sender_id is null then raise exception 'Sign in as the sender'; end if;
  if not exists(select 1 from public.courier_jobs j where j.id=p_job_id and j.sender_id=v_sender_id) then
    raise exception 'This courier request does not belong to your account';
  end if;
  return query
  select o.id,o.offered_fare,o.passenger_counter_fare,o.driver_counter_fare,
    o.status,o.negotiation_status,
    coalesce(nullif(pg_catalog.split_part(pg_catalog.btrim(p.full_name),' ',1),''),'TIMOVO driver'),
    v.vehicle_type,v.make,v.model,v.color,v.plate_number
  from public.courier_driver_offers o
  join public.drivers d on d.id=o.driver_id and d.verification_status='approved'
  join public.vehicles v on v.id=o.vehicle_id and v.driver_id=o.driver_id
    and v.verification_status='approved'
    and public.vehicle_has_current_documents(v.id)
    and public.driver_has_current_license(o.driver_id)
  left join public.profiles p on p.id=o.driver_id
  where o.job_id=p_job_id
  order by o.created_at desc;
end;
$function$;

revoke all on function public.sender_list_courier_offers(uuid) from public,anon;
grant execute on function public.sender_list_courier_offers(uuid) to authenticated;
comment on function public.sender_list_courier_offers(uuid) is
  'Returns fare and approved driver/vehicle identity only to the sender who owns the courier request; excludes phone numbers and private minimum fares.';

revoke all on function public.driver_submit_courier_offer(uuid,numeric,numeric,uuid) from public,anon;
revoke all on function public.sender_counter_courier_offer(uuid,numeric) from public,anon;
revoke all on function public.driver_respond_to_courier_counter(uuid,boolean) from public,anon;
revoke all on function public.sender_accept_courier_offer(uuid) from public,anon;
revoke all on function public.driver_counter_sender_courier_offer(uuid,numeric) from public,anon;
grant execute on function public.driver_submit_courier_offer(uuid,numeric,numeric,uuid) to authenticated;
grant execute on function public.sender_counter_courier_offer(uuid,numeric) to authenticated;
grant execute on function public.driver_respond_to_courier_counter(uuid,boolean) to authenticated;
grant execute on function public.sender_accept_courier_offer(uuid) to authenticated;
grant execute on function public.driver_counter_sender_courier_offer(uuid,numeric) to authenticated;

comment on table public.courier_offer_private_terms is
  'Driver-only courier minimum fare; sender cannot read the value.';
commit;
