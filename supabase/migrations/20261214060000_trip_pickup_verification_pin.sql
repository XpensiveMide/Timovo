-- TIMOVO pickup PIN: the passenger receives a private six-digit code after driver assignment.
-- Drivers must verify it before a trip can move from arrived to in_progress.

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists private.timovo_booking_pickup_codes (
  booking_id uuid primary key references public.bookings(id) on delete cascade,
  customer_id uuid not null,
  driver_id uuid not null,
  pickup_code text not null check (pickup_code ~ '^[0-9]{6}$'),
  attempt_count integer not null default 0 check (attempt_count between 0 and 5),
  locked_until timestamptz,
  verified_at timestamptz,
  created_at timestamptz not null default pg_catalog.now()
);

alter table private.timovo_booking_pickup_codes enable row level security;
revoke all on table private.timovo_booking_pickup_codes from public, anon, authenticated;

create or replace function private.manage_booking_pickup_code()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_bytes bytea;
  v_value bigint;
  v_code text;
  v_should_issue boolean := false;
begin
  if new.status in ('completed','cancelled') then
    delete from private.timovo_booking_pickup_codes where booking_id = new.id;
    return new;
  end if;

  if tg_op = 'INSERT' then
    v_should_issue := true;
  else
    v_should_issue := old.status is distinct from new.status
      or old.driver_id is distinct from new.driver_id;
  end if;

  if new.status = 'accepted' and new.driver_id is not null and v_should_issue then
    v_bytes := extensions.gen_random_bytes(4);
    v_value := get_byte(v_bytes,0)::bigint * 16777216
      + get_byte(v_bytes,1)::bigint * 65536
      + get_byte(v_bytes,2)::bigint * 256
      + get_byte(v_bytes,3)::bigint;
    v_code := pg_catalog.lpad((100000 + (v_value % 900000))::text,6,'0');

    insert into private.timovo_booking_pickup_codes(
      booking_id, customer_id, driver_id, pickup_code,
      attempt_count, locked_until, verified_at, created_at
    )
    values (
      new.id, new.customer_id, new.driver_id, v_code,
      0, null, null, pg_catalog.now()
    )
    on conflict (booking_id) do update
      set customer_id = excluded.customer_id,
          driver_id = excluded.driver_id,
          pickup_code = excluded.pickup_code,
          attempt_count = 0,
          locked_until = null,
          verified_at = null,
          created_at = pg_catalog.now();
  end if;

  return new;
end;
$function$;

revoke all on function private.manage_booking_pickup_code() from public, anon, authenticated;

drop trigger if exists trg_manage_booking_pickup_code on public.bookings;
create trigger trg_manage_booking_pickup_code
after insert or update on public.bookings
for each row execute function private.manage_booking_pickup_code();

-- Existing accepted/arrived trips also receive a PIN so the new rule does not strand them.
insert into private.timovo_booking_pickup_codes(
  booking_id, customer_id, driver_id, pickup_code
)
select
  b.id,
  b.customer_id,
  b.driver_id,
  pg_catalog.lpad((
    100000 + (
      (
        get_byte(r.bytes,0)::bigint * 16777216
        + get_byte(r.bytes,1)::bigint * 65536
        + get_byte(r.bytes,2)::bigint * 256
        + get_byte(r.bytes,3)::bigint
      ) % 900000
    )
  )::text,6,'0')
from public.bookings b
cross join lateral (select extensions.gen_random_bytes(4) as bytes) r
where b.status in ('accepted','arrived')
  and b.driver_id is not null
on conflict (booking_id) do nothing;

create or replace function public.customer_get_pickup_code(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := auth.uid();
  v_code text;
begin
  if v_user is null then
    raise exception 'Sign in as the passenger to view this pickup code' using errcode = '42501';
  end if;

  select c.pickup_code into v_code
  from private.timovo_booking_pickup_codes c
  join public.bookings b on b.id = c.booking_id
  where b.id = p_booking_id
    and b.customer_id = v_user
    and c.customer_id = v_user
    and c.driver_id = b.driver_id
    and b.status in ('accepted','arrived');

  if v_code is null then
    raise exception 'A pickup code is available only for your assigned, active pickup' using errcode = 'P0002';
  end if;

  return pg_catalog.jsonb_build_object(
    'booking_id', p_booking_id,
    'pickup_code', v_code
  );
end;
$function$;

revoke all on function public.customer_get_pickup_code(uuid) from public, anon;
grant execute on function public.customer_get_pickup_code(uuid) to authenticated;

drop function if exists public.driver_update_trip_status(uuid,text);

create function public.driver_update_trip_status(
  p_booking_id uuid,
  p_next_status text,
  p_pickup_code text
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
  v_pickup private.timovo_booking_pickup_codes%rowtype;
  v_attempts integer;
begin
  if v_driver_id is null then
    raise exception 'Sign in as the assigned driver to update this trip';
  end if;

  if exists (
    select 1 from public.admin_users a where a.user_id = v_driver_id
  ) then
    raise exception 'Administrator accounts cannot update driver trip status';
  end if;

  if p_next_status is null or p_next_status not in ('arrived','in_progress','completed') then
    raise exception 'Invalid trip update';
  end if;

  select * into v_booking
  from public.bookings
  where id = p_booking_id
  for update;

  if not found or v_booking.driver_id is distinct from v_driver_id then
    raise exception 'This trip is not assigned to your driver account';
  end if;

  if p_next_status = 'arrived' and v_booking.status <> 'accepted' then
    raise exception 'You can mark arrival only after the trip is accepted';
  elsif p_next_status = 'in_progress' and v_booking.status <> 'arrived' then
    raise exception 'Mark arrival before starting the trip';
  elsif p_next_status = 'completed' and v_booking.status <> 'in_progress' then
    raise exception 'Only an active trip can be completed';
  end if;

  if p_next_status = 'in_progress' then
    select * into v_driver
    from public.drivers d
    where d.id = v_driver_id
    for share;

    if not found
      or v_driver.verification_status <> 'approved'
      or not public.driver_has_current_license(v_driver_id)
    then
      raise exception 'Your driver approval or licence is no longer current. Contact TIMOVO support before starting this trip.';
    end if;

    if v_booking.vehicle_id is null or not exists (
      select 1
      from public.vehicles v
      where v.id = v_booking.vehicle_id
        and v.driver_id = v_driver_id
        and v.verification_status = 'approved'
        and public.vehicle_has_current_documents(v.id)
    ) then
      raise exception 'The vehicle assigned to this trip is no longer approved or its documents are no longer current. Do not start this trip.';
    end if;

    if p_pickup_code is null or p_pickup_code !~ '^[0-9]{6}$' then
      return pg_catalog.jsonb_build_object(
        'ok', false,
        'message', 'Ask the passenger for their six-digit TIMOVO pickup code before starting.'
      );
    end if;

    select * into v_pickup
    from private.timovo_booking_pickup_codes
    where booking_id = p_booking_id
      and customer_id = v_booking.customer_id
      and driver_id = v_driver_id
    for update;

    if not found then
      return pg_catalog.jsonb_build_object(
        'ok', false,
        'message', 'This trip has no active pickup code. Refresh the trip or contact TIMOVO support.'
      );
    end if;

    if v_pickup.locked_until is not null and v_pickup.locked_until > pg_catalog.now() then
      return pg_catalog.jsonb_build_object(
        'ok', false,
        'message', 'Pickup code attempts are temporarily locked. Ask the passenger to contact TIMOVO support.'
      );
    elsif v_pickup.locked_until is not null and v_pickup.locked_until <= pg_catalog.now() then
      update private.timovo_booking_pickup_codes
      set attempt_count = 0, locked_until = null
      where booking_id = p_booking_id;
      v_pickup.attempt_count := 0;
    end if;

    if v_pickup.verified_at is not null then
      return pg_catalog.jsonb_build_object(
        'ok', false,
        'message', 'This pickup code has already been used.'
      );
    end if;

    if v_pickup.pickup_code <> p_pickup_code then
      v_attempts := least(5, v_pickup.attempt_count + 1);
      update private.timovo_booking_pickup_codes
      set attempt_count = v_attempts,
          locked_until = case
            when v_attempts >= 5 then pg_catalog.now() + interval '15 minutes'
            else null
          end
      where booking_id = p_booking_id;

      return pg_catalog.jsonb_build_object(
        'ok', false,
        'message', case
          when v_attempts >= 5 then 'Too many incorrect codes. Try again in 15 minutes after confirming the passenger code.'
          else 'That pickup code does not match. Check the six digits with the passenger and try again.'
        end
      );
    end if;

    update private.timovo_booking_pickup_codes
    set verified_at = pg_catalog.now(), attempt_count = 0, locked_until = null
    where booking_id = p_booking_id;
  end if;

  perform pg_catalog.set_config('timovo.accept_offer','on',true);

  if p_next_status = 'arrived' then
    update public.bookings
    set status = 'arrived', driver_arrived_at = pg_catalog.now()
    where id = p_booking_id;
  elsif p_next_status = 'in_progress' then
    update public.bookings
    set status = 'in_progress', trip_started_at = pg_catalog.now()
    where id = p_booking_id;
  else
    update public.bookings
    set status = 'completed', trip_completed_at = pg_catalog.now()
    where id = p_booking_id;
  end if;

  return pg_catalog.jsonb_build_object('ok', true, 'booking_id',p_booking_id,'status',p_next_status);
end;
$function$;

revoke all on function public.driver_update_trip_status(uuid,text,text) from public, anon;
grant execute on function public.driver_update_trip_status(uuid,text,text) to authenticated, service_role;
