-- TIMOVO pickup PIN: passenger-held one-time code verified by the assigned driver.
-- Private hash only; no direct client table access. Enforced before trip start.

begin;

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.booking_pickup_verifications (
  booking_id uuid primary key references public.bookings(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  driver_id uuid not null references auth.users(id) on delete cascade,
  pin_hash text not null,
  issued_at timestamptz not null default pg_catalog.now(),
  expires_at timestamptz not null,
  verified_at timestamptz,
  failed_attempts integer not null default 0 check (failed_attempts between 0 and 5),
  locked_until timestamptz
);

alter table public.booking_pickup_verifications enable row level security;
revoke all on public.booking_pickup_verifications from public, anon, authenticated;

create or replace function public.customer_issue_pickup_pin(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_customer_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_pin text;
  v_issued_at timestamptz;
  v_verified_at timestamptz;
  v_locked_until timestamptz;
  v_random_value bigint;
  v_random_bytes bytea;
begin
  if v_customer_id is null then
    raise exception 'Sign in as the passenger for this booking';
  end if;

  select * into v_booking
  from public.bookings
  where id = p_booking_id
  for update;

  if not found or v_booking.customer_id is distinct from v_customer_id
     or v_booking.driver_id is null
     or (v_booking.status is distinct from 'accepted' and v_booking.status is distinct from 'arrived') then
    raise exception 'Pickup PIN is available only for your active assigned trip';
  end if;

  select issued_at, verified_at, locked_until into v_issued_at, v_verified_at, v_locked_until
  from public.booking_pickup_verifications
  where booking_id = p_booking_id;

  if v_verified_at is not null then
    raise exception 'Pickup has already been verified for this trip';
  end if;

  if v_locked_until is not null and v_locked_until > pg_catalog.now() then
    raise exception 'Pickup PIN is temporarily locked after repeated incorrect attempts';
  end if;

  if v_issued_at is not null and v_issued_at > pg_catalog.now() - interval '30 seconds' then
    raise exception 'Please wait 30 seconds before requesting a replacement pickup PIN';
  end if;

  v_random_bytes := extensions.gen_random_bytes(4);
  v_random_value := (pg_catalog.get_byte(v_random_bytes,0)::bigint * 16777216)
    + (pg_catalog.get_byte(v_random_bytes,1)::bigint * 65536)
    + (pg_catalog.get_byte(v_random_bytes,2)::bigint * 256)
    + pg_catalog.get_byte(v_random_bytes,3)::bigint;
  v_pin := lpad((100000 + (v_random_value % 900000)::integer)::text, 6, '0');

  insert into public.booking_pickup_verifications (
    booking_id, customer_id, driver_id, pin_hash, issued_at, expires_at,
    verified_at, failed_attempts, locked_until
  )
  values (
    p_booking_id, v_customer_id, v_booking.driver_id,
    extensions.crypt(v_pin, extensions.gen_salt('bf')),
    pg_catalog.now(), pg_catalog.now() + interval '20 minutes',
    null, 0, null
  )
  on conflict (booking_id) do update
  set customer_id = excluded.customer_id,
      driver_id = excluded.driver_id,
      pin_hash = excluded.pin_hash,
      issued_at = excluded.issued_at,
      expires_at = excluded.expires_at,
      verified_at = null,
      failed_attempts = 0,
      locked_until = null;

  return jsonb_build_object(
    'booking_id', p_booking_id,
    'pickup_pin', v_pin,
    'expires_at', pg_catalog.now() + interval '20 minutes'
  );
end;
$function$;

create or replace function public.driver_verify_pickup_pin(
  p_booking_id uuid,
  p_pin text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_verification public.booking_pickup_verifications%rowtype;
begin
  if v_driver_id is null then
    raise exception 'Sign in as the assigned driver';
  end if;

  if p_pin is null or p_pin !~ '^[0-9]{6}$' then
    return jsonb_build_object('verified', false, 'message', 'Enter the six-digit pickup PIN');
  end if;

  select * into v_booking
  from public.bookings
  where id = p_booking_id
  for update;

  if not found or v_booking.driver_id is distinct from v_driver_id
     or v_booking.status is distinct from 'arrived' then
    raise exception 'Only the assigned driver can verify pickup for an arrived trip';
  end if;

  select * into v_verification
  from public.booking_pickup_verifications
  where booking_id = p_booking_id
  for update;

  if not found or v_verification.driver_id is distinct from v_driver_id
     or v_verification.customer_id is distinct from v_booking.customer_id then
    return jsonb_build_object('verified', false, 'message', 'The passenger has not issued a pickup PIN yet');
  end if;

  if v_verification.verified_at is not null then
    return jsonb_build_object('verified', true, 'message', 'Pickup already verified');
  end if;

  if v_verification.locked_until is not null and v_verification.locked_until > pg_catalog.now() then
    return jsonb_build_object('verified', false, 'message', 'Too many incorrect attempts. Ask the passenger to issue a new PIN after the cooldown.');
  end if;

  if v_verification.expires_at <= pg_catalog.now() then
    return jsonb_build_object('verified', false, 'message', 'This pickup PIN has expired. Ask the passenger to issue a new one.');
  end if;

  if extensions.crypt(p_pin, v_verification.pin_hash) <> v_verification.pin_hash then
    update public.booking_pickup_verifications
    set failed_attempts = least(failed_attempts + 1, 5),
        locked_until = case when failed_attempts + 1 >= 5
          then pg_catalog.now() + interval '15 minutes'
          else locked_until end
    where booking_id = p_booking_id;

    return jsonb_build_object(
      'verified', false,
      'attempts_remaining', greatest(4 - v_verification.failed_attempts, 0),
      'message', 'That PIN is incorrect'
    );
  end if;

  update public.booking_pickup_verifications
  set verified_at = pg_catalog.now()
  where booking_id = p_booking_id;

  return jsonb_build_object('verified', true, 'message', 'Passenger pickup PIN verified');
end;
$function$;

-- A driver cannot move an arrived trip into progress until the passenger's
-- one-time pickup PIN has been verified on the server.
create or replace function public.driver_update_trip_status(
  p_booking_id uuid,
  p_next_status text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
begin
  if v_driver_id is null then
    raise exception 'Sign in as the assigned driver to update this trip';
  end if;

  if p_next_status is null
    or p_next_status not in ('arrived','in_progress','completed') then
    raise exception 'Invalid trip update';
  end if;

  select * into v_booking
  from public.bookings
  where id = p_booking_id
  for update;

  if not found or v_booking.driver_id is distinct from v_driver_id then
    raise exception 'This trip is not assigned to your driver account';
  end if;

  if p_next_status = 'arrived' and v_booking.status is distinct from 'accepted' then
    raise exception 'You can mark arrival only after the trip is accepted';
  elsif p_next_status = 'in_progress' and v_booking.status is distinct from 'arrived' then
    raise exception 'Mark arrival before starting the trip';
  elsif p_next_status = 'completed' and v_booking.status is distinct from 'in_progress' then
    raise exception 'Only an active trip can be completed';
  end if;

  if p_next_status = 'in_progress' and not exists (
    select 1
    from public.booking_pickup_verifications v
    where v.booking_id = p_booking_id
      and v.driver_id = v_driver_id
      and v.customer_id = v_booking.customer_id
      and v.verified_at is not null
      and v.verified_at <= v.expires_at
  ) then
    raise exception 'Verify the passenger pickup PIN before starting the trip';
  end if;

  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  if p_next_status = 'arrived' then
    update public.bookings
    set status='arrived', driver_arrived_at=pg_catalog.now()
    where id=p_booking_id;
  elsif p_next_status = 'in_progress' then
    update public.bookings
    set status='in_progress', trip_started_at=pg_catalog.now()
    where id=p_booking_id;
  else
    update public.bookings
    set status='completed', trip_completed_at=pg_catalog.now()
    where id=p_booking_id;
  end if;

  return jsonb_build_object('booking_id',p_booking_id,'status',p_next_status);
end;
$function$;

revoke all on function public.customer_issue_pickup_pin(uuid) from public, anon;
revoke all on function public.driver_verify_pickup_pin(uuid,text) from public, anon;
revoke all on function public.driver_update_trip_status(uuid,text) from public, anon;
grant execute on function public.customer_issue_pickup_pin(uuid) to authenticated;
grant execute on function public.driver_verify_pickup_pin(uuid,text) to authenticated;
grant execute on function public.driver_update_trip_status(uuid,text) to authenticated;

comment on table public.booking_pickup_verifications is
  'Private one-time pickup PIN hashes. No direct client table access; only passenger issue and assigned-driver verification RPCs.';

commit;
