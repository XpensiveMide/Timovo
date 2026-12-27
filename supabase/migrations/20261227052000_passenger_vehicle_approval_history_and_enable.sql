-- Preserve every passenger vehicle decision and activate the approval gate only with the matching UI.
-- Release order: deploy the client that checks this flag first, then apply this migration.
-- Applying the database gate before the client is live would block legacy trip-start screens.
create table if not exists public.booking_vehicle_approval_events (
  id uuid primary key default gen_random_uuid(),
  event_sequence bigint generated always as identity unique,
  booking_id uuid not null references public.bookings(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  driver_id uuid not null,
  vehicle_id uuid not null,
  driver_name text,
  vehicle_make text,
  vehicle_model text,
  vehicle_color text,
  plate_number text,
  decision text not null check(decision in ('approved','rejected')),
  decided_at timestamptz not null default now()
);
create index if not exists booking_vehicle_approval_events_booking_time_idx
  on public.booking_vehicle_approval_events(booking_id,event_sequence);
alter table public.booking_vehicle_approval_events enable row level security;
revoke all on public.booking_vehicle_approval_events from public,anon,authenticated,service_role;

create or replace function private.timovo_reject_vehicle_approval_event_mutation()
returns trigger
language plpgsql
security definer
set search_path=pg_catalog
as $function$
begin
  raise exception 'Vehicle approval history is immutable';
end;
$function$;
revoke all on function private.timovo_reject_vehicle_approval_event_mutation() from public,anon,authenticated,service_role;
drop trigger if exists booking_vehicle_approval_events_immutable on public.booking_vehicle_approval_events;
create trigger booking_vehicle_approval_events_immutable
before update or delete on public.booking_vehicle_approval_events
for each row execute function private.timovo_reject_vehicle_approval_event_mutation();

create or replace function public.customer_passenger_vehicle_approval_is_enabled()
returns boolean
language plpgsql
security definer
set search_path=pg_catalog
as $function$
declare
  v_user uuid:=auth.uid();
begin
  if v_user is null or not private.timovo_session_is_active()
    or not exists(select 1 from public.profiles p where p.id=v_user and p.role='customer')
    or exists(select 1 from public.drivers d where d.id=v_user)
    or exists(select 1 from public.admin_users a where a.user_id=v_user) then
    raise exception 'Only an active passenger session can check this feature' using errcode='42501';
  end if;
  return private.timovo_passenger_vehicle_approval_enabled();
end;
$function$;
revoke all on function public.customer_passenger_vehicle_approval_is_enabled() from public,anon;
grant execute on function public.customer_passenger_vehicle_approval_is_enabled() to authenticated;

create or replace function public.customer_review_assigned_vehicle(
  p_booking_id uuid,
  p_decision text
) returns jsonb
language plpgsql
security definer
set search_path=pg_catalog
as $function$
declare
  v_user uuid:=auth.uid();
  v_booking public.bookings%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_decided_at timestamptz:=now();
begin
  if not private.timovo_passenger_vehicle_approval_enabled() then
    raise exception 'Passenger vehicle confirmation is not enabled yet';
  end if;
  if v_user is null or not private.timovo_session_is_active()
    or not exists(select 1 from public.profiles p where p.id=v_user and p.role='customer') then
    raise exception 'Sign in with your active passenger TIMOVO session to review this vehicle' using errcode='42501';
  end if;
  if p_decision is null or p_decision not in ('approved','rejected') then
    raise exception 'Choose approve or reject';
  end if;
  if exists(select 1 from public.admin_users where user_id=v_user)
    or exists(select 1 from public.drivers where id=v_user) then
    raise exception 'Only the passenger who booked this trip can review its vehicle' using errcode='42501';
  end if;

  select * into v_booking from public.bookings
  where id=p_booking_id and customer_id=v_user
  for update;
  if not found or v_booking.status<>'arrived' then
    raise exception 'Review the exact vehicle only after your assigned driver has arrived';
  end if;
  if v_booking.driver_id is null or v_booking.vehicle_id is null then
    raise exception 'The exact driver and vehicle must be assigned before review';
  end if;

  select * into v_vehicle from public.vehicles
  where id=v_booking.vehicle_id and driver_id=v_booking.driver_id
    and verification_status='approved'
    and public.vehicle_has_current_documents(id)
  for share;
  if not found then
    raise exception 'The assigned vehicle is no longer approved or its documents are not current';
  end if;

  insert into public.booking_vehicle_approval_events(
    booking_id,customer_id,driver_id,vehicle_id,driver_name,
    vehicle_make,vehicle_model,vehicle_color,plate_number,decision,decided_at
  ) values(
    p_booking_id,v_user,v_booking.driver_id,v_booking.vehicle_id,
    (select p.full_name from public.profiles p where p.id=v_booking.driver_id),
    v_vehicle.make,v_vehicle.model,v_vehicle.color,v_vehicle.plate_number,p_decision,v_decided_at
  );

  insert into public.booking_vehicle_approvals(
    booking_id,customer_id,driver_id,vehicle_id,decision,decided_at
  ) values(
    p_booking_id,v_user,v_booking.driver_id,v_booking.vehicle_id,p_decision,v_decided_at
  )
  on conflict(booking_id) do update set
    customer_id=excluded.customer_id,
    driver_id=excluded.driver_id,
    vehicle_id=excluded.vehicle_id,
    decision=excluded.decision,
    decided_at=excluded.decided_at;

  return jsonb_build_object(
    'booking_id',p_booking_id,'driver_id',v_booking.driver_id,'vehicle_id',v_booking.vehicle_id,
    'decision',p_decision,'decided_at',v_decided_at
  );
end;
$function$;
revoke all on function public.customer_review_assigned_vehicle(uuid,text) from public,anon;
grant execute on function public.customer_review_assigned_vehicle(uuid,text) to authenticated;

create or replace function public.customer_get_assigned_vehicle_decision(
  p_booking_id uuid
) returns jsonb
language plpgsql
security definer
set search_path=pg_catalog
as $function$
declare
  v_user uuid:=auth.uid();
  v_booking public.bookings%rowtype;
  v_decision public.booking_vehicle_approvals%rowtype;
begin
  if not private.timovo_passenger_vehicle_approval_enabled() then
    raise exception 'Passenger vehicle confirmation is not enabled yet';
  end if;
  if v_user is null or not private.timovo_session_is_active()
    or not exists(select 1 from public.profiles p where p.id=v_user and p.role='customer')
    or exists(select 1 from public.drivers d where d.id=v_user)
    or exists(select 1 from public.admin_users a where a.user_id=v_user) then
    raise exception 'Sign in with your active passenger TIMOVO session to view vehicle approval' using errcode='42501';
  end if;
  select * into v_booking from public.bookings
  where id=p_booking_id and customer_id=v_user for share;
  if not found then raise exception 'Booking not found for this account'; end if;
  select * into v_decision from public.booking_vehicle_approvals
  where booking_id=p_booking_id and customer_id=v_user
    and driver_id=v_booking.driver_id and vehicle_id=v_booking.vehicle_id;
  if not found then return jsonb_build_object('decision',null); end if;
  return jsonb_build_object('decision',v_decision.decision,'decided_at',v_decision.decided_at,'vehicle_id',v_decision.vehicle_id);
end;
$function$;
revoke all on function public.customer_get_assigned_vehicle_decision(uuid) from public,anon;
grant execute on function public.customer_get_assigned_vehicle_decision(uuid) to authenticated;

create or replace function public.customer_get_assigned_vehicle_decision_history(
  p_booking_id uuid
) returns jsonb
language plpgsql
security definer
set search_path=pg_catalog
as $function$
declare
  v_user uuid:=auth.uid();
  v_booking public.bookings%rowtype;
  v_events jsonb;
begin
  if not private.timovo_passenger_vehicle_approval_enabled() then
    raise exception 'Passenger vehicle confirmation is not enabled yet';
  end if;
  if v_user is null or not private.timovo_session_is_active()
    or not exists(select 1 from public.profiles p where p.id=v_user and p.role='customer') then
    raise exception 'Sign in with your active passenger TIMOVO session to view vehicle history' using errcode='42501';
  end if;
  if exists(select 1 from public.admin_users where user_id=v_user)
    or exists(select 1 from public.drivers where id=v_user) then
    raise exception 'Only the passenger can view this vehicle history' using errcode='42501';
  end if;
  select * into v_booking from public.bookings
  where id=p_booking_id and customer_id=v_user for share;
  if not found then raise exception 'Booking not found for this account'; end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'decision',e.decision,'decided_at',e.decided_at,'driver_name',e.driver_name,
    'vehicle_make',e.vehicle_make,'vehicle_model',e.vehicle_model,
    'vehicle_color',e.vehicle_color,'plate_number',e.plate_number
  ) order by e.event_sequence),'[]'::jsonb)
  into v_events
  from public.booking_vehicle_approval_events e
  where e.booking_id=p_booking_id and e.customer_id=v_user;
  return jsonb_build_object('events',v_events);
end;
$function$;
revoke all on function public.customer_get_assigned_vehicle_decision_history(uuid) from public,anon;
grant execute on function public.customer_get_assigned_vehicle_decision_history(uuid) to authenticated;

insert into private.timovo_feature_flags(feature_key,enabled,updated_at)
values('passenger_vehicle_approval',true,now())
on conflict(feature_key) do update set enabled=true,updated_at=now();
