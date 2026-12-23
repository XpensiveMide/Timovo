begin;

-- Keep the database gate closed by default. Installing this migration must
-- never strand existing trips while the passenger UI is still feature-flagged off.
create table if not exists private.timovo_feature_flags (
  feature_key text primary key,
  enabled boolean not null default false,
  updated_at timestamptz not null default now()
);
alter table private.timovo_feature_flags enable row level security;
revoke all on table private.timovo_feature_flags from public, anon, authenticated, service_role;
insert into private.timovo_feature_flags(feature_key,enabled)
values ('passenger_vehicle_approval',false)
on conflict (feature_key) do nothing;

create or replace function private.timovo_passenger_vehicle_approval_enabled()
returns boolean
language sql
stable
security definer
set search_path = pg_catalog
as $function$
  select coalesce((
    select f.enabled
    from private.timovo_feature_flags f
    where f.feature_key='passenger_vehicle_approval'
  ),false);
$function$;
revoke all on function private.timovo_passenger_vehicle_approval_enabled()
  from public,anon,authenticated,service_role;

create table if not exists public.booking_vehicle_approvals (
  booking_id uuid primary key references public.bookings(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  driver_id uuid not null references public.drivers(id) on delete cascade,
  vehicle_id uuid not null references public.vehicles(id) on delete restrict,
  decision text not null check (decision in ('approved','rejected')),
  decided_at timestamptz not null default now(),
  constraint booking_vehicle_approval_identity_unique unique (booking_id, customer_id, driver_id, vehicle_id)
);

alter table public.booking_vehicle_approvals enable row level security;
drop policy if exists "Passengers read their own booking vehicle decisions" on public.booking_vehicle_approvals;
create policy "Passengers read their own booking vehicle decisions"
on public.booking_vehicle_approvals for select to authenticated
using (customer_id = (select auth.uid()));

revoke all on public.booking_vehicle_approvals from public, anon, authenticated;

create or replace function public.customer_review_assigned_vehicle(
  p_booking_id uuid,
  p_decision text
) returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_user uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_vehicle public.vehicles%rowtype;
begin
  if not private.timovo_passenger_vehicle_approval_enabled() then
    raise exception 'Passenger vehicle confirmation is not enabled yet';
  end if;
  if v_user is null or not private.timovo_session_is_active() then
    raise exception 'Sign in with your active TIMOVO session to review this vehicle'
      using errcode = '42501';
  end if;
  if p_decision not in ('approved','rejected') then
    raise exception 'Choose approve or reject';
  end if;
  if exists (select 1 from public.admin_users where user_id = v_user)
     or exists (select 1 from public.drivers where id = v_user) then
    raise exception 'Only the passenger who booked this trip can review its vehicle'
      using errcode = '42501';
  end if;

  select * into v_booking
  from public.bookings
  where id = p_booking_id and customer_id = v_user
  for update;

  if not found or v_booking.status not in ('accepted','arrived') then
    raise exception 'Vehicle review is available only for your assigned trip before it starts';
  end if;
  if v_booking.driver_id is null or v_booking.vehicle_id is null then
    raise exception 'The exact driver and vehicle must be assigned before review';
  end if;

  select * into v_vehicle
  from public.vehicles
  where id = v_booking.vehicle_id
    and driver_id = v_booking.driver_id
    and verification_status = 'approved'
    and public.vehicle_has_current_documents(id)
  for share;

  if not found then
    raise exception 'The assigned vehicle is no longer approved or its documents are not current';
  end if;

  insert into public.booking_vehicle_approvals
    (booking_id,customer_id,driver_id,vehicle_id,decision,decided_at)
  values
    (p_booking_id,v_user,v_booking.driver_id,v_booking.vehicle_id,p_decision,now())
  on conflict (booking_id) do update
    set customer_id = excluded.customer_id,
        driver_id = excluded.driver_id,
        vehicle_id = excluded.vehicle_id,
        decision = excluded.decision,
        decided_at = excluded.decided_at;

  return jsonb_build_object(
    'booking_id',p_booking_id,
    'driver_id',v_booking.driver_id,
    'vehicle_id',v_booking.vehicle_id,
    'decision',p_decision,
    'decided_at',now()
  );
end;
$function$;

revoke all on function public.customer_review_assigned_vehicle(uuid,text) from public, anon;
grant execute on function public.customer_review_assigned_vehicle(uuid,text) to authenticated;

create or replace function public.customer_get_assigned_vehicle_decision(
  p_booking_id uuid
) returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_user uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_decision public.booking_vehicle_approvals%rowtype;
begin
  if not private.timovo_passenger_vehicle_approval_enabled() then
    raise exception 'Passenger vehicle confirmation is not enabled yet';
  end if;
  if v_user is null or not private.timovo_session_is_active() then
    raise exception 'Sign in with your active TIMOVO session to view vehicle approval'
      using errcode = '42501';
  end if;
  if exists (select 1 from public.admin_users where user_id = v_user)
     or exists (select 1 from public.drivers where id = v_user) then
    raise exception 'Only the passenger can view this vehicle decision'
      using errcode = '42501';
  end if;
  select * into v_booking from public.bookings
  where id = p_booking_id and customer_id = v_user
  for share;
  if not found then raise exception 'Booking not found for this account'; end if;
  select * into v_decision from public.booking_vehicle_approvals
  where booking_id = p_booking_id
    and customer_id = v_user
    and driver_id = v_booking.driver_id
    and vehicle_id = v_booking.vehicle_id;
  if not found then return jsonb_build_object('decision',null); end if;
  return jsonb_build_object(
    'decision',v_decision.decision,
    'decided_at',v_decision.decided_at,
    'vehicle_id',v_decision.vehicle_id
  );
end;
$function$;

revoke all on function public.customer_get_assigned_vehicle_decision(uuid) from public, anon;
grant execute on function public.customer_get_assigned_vehicle_decision(uuid) to authenticated;

create or replace function public.timovo_require_passenger_vehicle_approval()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
begin
  if not private.timovo_passenger_vehicle_approval_enabled() then
    return new;
  end if;
  if old.status = 'arrived' and new.status = 'in_progress' then
    if new.vehicle_id is null or not exists (
      select 1
      from public.booking_vehicle_approvals a
      join public.vehicles v
        on v.id = a.vehicle_id
       and v.driver_id = a.driver_id
       and v.verification_status = 'approved'
       and public.vehicle_has_current_documents(v.id)
      where a.booking_id = new.id
        and a.customer_id = new.customer_id
        and a.driver_id = new.driver_id
        and a.vehicle_id = new.vehicle_id
        and a.decision = 'approved'
    ) then
      raise exception 'Passenger approval of the exact assigned vehicle is required before the trip can start';
    end if;
  end if;
  return new;
end;
$function$;

drop trigger if exists require_passenger_vehicle_approval_before_trip_start on public.bookings;
create trigger require_passenger_vehicle_approval_before_trip_start
before update of status on public.bookings
for each row
when (old.status = 'arrived' and new.status = 'in_progress')
execute function public.timovo_require_passenger_vehicle_approval();

revoke all on function public.timovo_require_passenger_vehicle_approval() from public, anon, authenticated, service_role;

commit;
