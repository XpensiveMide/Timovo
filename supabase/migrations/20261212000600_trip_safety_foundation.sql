-- TIMOVO Safety & Trust foundation (branch-only; do not apply to production without approval).
-- Adds booking-bound pickup PINs, private emergency-contact records, and expiring
-- revocable trip-share tokens. No SMS provider or emergency-response dispatch is
-- implied by this schema.

create table if not exists public.trip_security (
  booking_id uuid primary key references public.bookings(id) on delete cascade,
  pickup_pin_hash bytea,
  pickup_pin_attempts integer not null default 0 check (pickup_pin_attempts between 0 and 5),
  pickup_pin_locked_until timestamptz,
  pickup_pin_verified_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.trip_emergency_contacts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  contact_name text not null check (char_length(btrim(contact_name)) between 2 and 80),
  phone_e164 text not null check (phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
  relationship text not null check (char_length(btrim(relationship)) between 2 and 40),
  verification_status text not null default 'unverified'
    check (verification_status in ('unverified','pending','verified')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, phone_e164)
);

create index if not exists trip_emergency_contacts_user_idx
  on public.trip_emergency_contacts(user_id, created_at desc);

-- Limit each account to three saved contacts; serialize concurrent inserts on
-- the owner's profile row so parallel requests cannot exceed the cap.
create or replace function public.timovo_limit_emergency_contacts()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare v_count integer;
begin
  perform 1 from public.profiles p where p.id = new.user_id for update;
  if not found then raise exception 'Account profile not found'; end if;
  select count(*)::integer into v_count
  from public.trip_emergency_contacts c where c.user_id = new.user_id;
  if v_count >= 3 then raise exception 'You can save up to three emergency contacts'; end if;
  return new;
end;
$function$;

revoke all on function public.timovo_limit_emergency_contacts() from public, anon, authenticated;
drop trigger if exists timovo_limit_emergency_contacts on public.trip_emergency_contacts;
create trigger timovo_limit_emergency_contacts
before insert on public.trip_emergency_contacts
for each row execute function public.timovo_limit_emergency_contacts();

create table if not exists public.trip_share_tokens (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  created_by uuid not null references public.profiles(id) on delete cascade,
  token_hash bytea not null unique,
  expires_at timestamptz not null,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  check (expires_at > created_at)
);

create index if not exists trip_share_tokens_booking_idx
  on public.trip_share_tokens(booking_id, expires_at desc);

alter table public.trip_security enable row level security;
alter table public.trip_emergency_contacts enable row level security;
alter table public.trip_share_tokens enable row level security;

-- No browser role receives direct SELECT on trip_security: even a hash of a
-- six-digit PIN is cheap to brute-force offline. Only the narrow RPCs may access it.

drop policy if exists "Users manage own emergency contacts" on public.trip_emergency_contacts;
create policy "Users manage own emergency contacts"
  on public.trip_emergency_contacts for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and verification_status = 'unverified');

drop policy if exists "Trip participants read own share tokens" on public.trip_share_tokens;
create policy "Trip participants read own share tokens"
  on public.trip_share_tokens for select to authenticated
  using (
    created_by = (select auth.uid())
    and exists (
      select 1 from public.bookings b
      where b.id = booking_id and (b.customer_id = (select auth.uid()) or b.driver_id = (select auth.uid()))
    )
  );

revoke all on public.trip_security from public, anon, authenticated;
revoke all on public.trip_emergency_contacts from anon, authenticated;
grant select, insert, update, delete on public.trip_emergency_contacts to authenticated;
revoke all on public.trip_share_tokens from anon, authenticated;
grant select on public.trip_share_tokens to authenticated;

create or replace function public.timovo_create_trip_security_on_accept()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status = 'accepted' and old.status is distinct from new.status then
    insert into public.trip_security(booking_id)
    values (new.id)
    on conflict (booking_id) do nothing;
  end if;
  return new;
end;
$function$;

revoke all on function public.timovo_create_trip_security_on_accept() from public, anon, authenticated;
drop trigger if exists timovo_create_trip_security_after_accept on public.bookings;
create trigger timovo_create_trip_security_after_accept
after update of status on public.bookings
for each row execute function public.timovo_create_trip_security_on_accept();

-- Passenger retrieves a fresh six-digit PIN. Refreshing the screen rotates the
-- PIN, so only the latest displayed code is valid. The database stores only a hash.
create or replace function public.customer_get_pickup_pin(p_booking_id uuid)
returns table (pickup_pin text, refreshed_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_pin text;
  v_random bytea;
  v_security public.trip_security%rowtype;
  v_now timestamptz := pg_catalog.now();
begin
  if v_uid is null then raise exception 'Sign in required'; end if;
  select * into v_booking from public.bookings
  where id = p_booking_id and customer_id = v_uid
  for update;
  if not found or v_booking.status not in ('accepted','arrived') then
    raise exception 'Pickup PIN is available only to the passenger on an accepted trip';
  end if;

  insert into public.trip_security(booking_id)
  values (p_booking_id) on conflict (booking_id) do nothing;

  select * into v_security from public.trip_security
  where booking_id = p_booking_id for update;
  if v_security.pickup_pin_verified_at is not null then
    raise exception 'The pickup PIN has already been verified for this trip';
  end if;

  v_random := extensions.gen_random_bytes(4);
  v_pin := pg_catalog.lpad((
    (pg_catalog.get_byte(v_random,0)::bigint * 16777216
     + pg_catalog.get_byte(v_random,1)::bigint * 65536
     + pg_catalog.get_byte(v_random,2)::bigint * 256
     + pg_catalog.get_byte(v_random,3)::bigint) % 1000000
  )::text,6,'0');

  update public.trip_security
  set pickup_pin_hash = extensions.digest(
        pg_catalog.convert_to(v_pin || ':' || p_booking_id::text,'UTF8'),'sha256'),
      pickup_pin_attempts = 0,
      pickup_pin_locked_until = null,
      pickup_pin_verified_at = null,
      updated_at = v_now
  where booking_id = p_booking_id;

  return query select v_pin, v_now;
end;
$function$;

revoke all on function public.customer_get_pickup_pin(uuid) from public, anon;
grant execute on function public.customer_get_pickup_pin(uuid) to authenticated;

-- Assigned driver verifies the current PIN. Five incorrect attempts lock
-- verification for fifteen minutes. The trip-start guard below is authoritative.
create or replace function public.driver_verify_pickup_pin(p_booking_id uuid, p_pickup_pin text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_security public.trip_security%rowtype;
  v_hash bytea;
begin
  if v_uid is null then raise exception 'Sign in required'; end if;
  if p_pickup_pin is null or p_pickup_pin !~ '^[0-9]{6}$' then
    raise exception 'Enter the six-digit passenger pickup PIN';
  end if;

  select * into v_booking from public.bookings
  where id = p_booking_id and driver_id = v_uid
  for update;
  if not found or v_booking.status <> 'arrived' then
    raise exception 'Only the assigned driver may verify the pickup PIN after recording arrival';
  end if;

  select * into v_security from public.trip_security
  where booking_id = p_booking_id for update;
  if not found or v_security.pickup_pin_hash is null then
    raise exception 'Ask the passenger to open their pickup PIN';
  end if;
  if v_security.pickup_pin_locked_until is not null
     and v_security.pickup_pin_locked_until > pg_catalog.now() then
    return pg_catalog.jsonb_build_object(
      'booking_id',p_booking_id,'verified',false,
      'locked_until',v_security.pickup_pin_locked_until,
      'attempts_remaining',0
    );
  end if;

  v_hash := extensions.digest(
    pg_catalog.convert_to(p_pickup_pin || ':' || p_booking_id::text,'UTF8'),'sha256'
  );

  if v_hash <> v_security.pickup_pin_hash then
    update public.trip_security
    set pickup_pin_attempts = least(pickup_pin_attempts + 1,5),
        pickup_pin_locked_until = case when pickup_pin_attempts + 1 >= 5
          then pg_catalog.now() + interval '15 minutes' else null end,
        updated_at = pg_catalog.now()
    where booking_id = p_booking_id;
    return pg_catalog.jsonb_build_object(
      'booking_id',p_booking_id,'verified',false,
      'attempts_remaining',greatest(0,4-v_security.pickup_pin_attempts),
      'locked_until',case when v_security.pickup_pin_attempts + 1 >= 5
        then pg_catalog.now() + interval '15 minutes' else null end
    );
  end if;

  update public.trip_security
  set pickup_pin_verified_at = pg_catalog.now(),
      pickup_pin_attempts = 0,
      pickup_pin_locked_until = null,
      updated_at = pg_catalog.now()
  where booking_id = p_booking_id;

  return pg_catalog.jsonb_build_object('booking_id',p_booking_id,'verified',true);
end;
$function$;

revoke all on function public.driver_verify_pickup_pin(uuid,text) from public, anon;
grant execute on function public.driver_verify_pickup_pin(uuid,text) to authenticated;

-- Enforce PIN verification for every newly protected trip, even if a client
-- attempts to update bookings directly instead of using the driver RPC.
create or replace function public.timovo_require_pickup_pin_before_trip_start()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status = 'in_progress' and old.status is distinct from new.status
     and exists (select 1 from public.trip_security s where s.booking_id = new.id)
     and not exists (
       select 1 from public.trip_security s
       where s.booking_id = new.id and s.pickup_pin_verified_at is not null
     ) then
    raise exception 'Verify the passenger pickup PIN before starting this trip';
  end if;
  return new;
end;
$function$;

revoke all on function public.timovo_require_pickup_pin_before_trip_start() from public, anon, authenticated;
drop trigger if exists timovo_require_pickup_pin_before_trip_start on public.bookings;
create trigger timovo_require_pickup_pin_before_trip_start
before update of status on public.bookings
for each row execute function public.timovo_require_pickup_pin_before_trip_start();

-- The caller must be a passenger or assigned driver. Token material is returned
-- once; only SHA-256 is stored. Tokens expire within two hours and can be revoked.
create or replace function public.create_trip_share_link(p_booking_id uuid, p_valid_minutes integer default 60)
returns table (share_token text, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_token text;
  v_expires timestamptz;
begin
  if v_uid is null then raise exception 'Sign in required'; end if;
  if p_valid_minutes is null or p_valid_minutes < 5 or p_valid_minutes > 120 then
    raise exception 'Share links must expire within 5 to 120 minutes';
  end if;
  select * into v_booking from public.bookings
  where id = p_booking_id
    and (customer_id = v_uid or driver_id = v_uid)
    and status in ('accepted','arrived','in_progress')
  for share;
  if not found then raise exception 'Only participants in an active trip can create a share link'; end if;

  -- Keep at most one active share link per participant and trip.
  update public.trip_share_tokens
  set revoked_at = pg_catalog.now()
  where booking_id = p_booking_id and created_by = v_uid and revoked_at is null;

  v_token := pg_catalog.encode(extensions.gen_random_bytes(32),'hex');
  v_expires := pg_catalog.now() + pg_catalog.make_interval(mins => p_valid_minutes);
  insert into public.trip_share_tokens(booking_id,created_by,token_hash,expires_at)
  values (p_booking_id,v_uid,extensions.digest(pg_catalog.convert_to(v_token,'UTF8'),'sha256'),v_expires);

  return query select v_token,v_expires;
end;
$function$;

revoke all on function public.create_trip_share_link(uuid,integer) from public, anon;
grant execute on function public.create_trip_share_link(uuid,integer) to authenticated;

create or replace function public.revoke_trip_share_link(p_share_token text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'Sign in required'; end if;
  if p_share_token is null or pg_catalog.length(p_share_token) <> 64 then
    raise exception 'Invalid trip-share token';
  end if;
  update public.trip_share_tokens
  set revoked_at = pg_catalog.now()
  where token_hash = extensions.digest(pg_catalog.convert_to(p_share_token,'UTF8'),'sha256')
    and created_by = v_uid and revoked_at is null;
  return found;
end;
$function$;

revoke all on function public.revoke_trip_share_link(text) from public, anon;
grant execute on function public.revoke_trip_share_link(text) to authenticated;

-- Public share resolution returns only trip state, city and rounded live position.
-- It never returns names, phone numbers, exact booking IDs or vehicle identifiers.
create or replace function public.resolve_trip_share_link(p_share_token text)
returns table (
  trip_status text,
  city text,
  approximate_latitude double precision,
  approximate_longitude double precision,
  location_updated_at timestamptz,
  expires_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $function$
  select b.status,
         b.city,
         case when dl.updated_at >= pg_catalog.now() - interval '120 seconds'
           then pg_catalog.round(dl.latitude::numeric,3)::double precision else null end,
         case when dl.updated_at >= pg_catalog.now() - interval '120 seconds'
           then pg_catalog.round(dl.longitude::numeric,3)::double precision else null end,
         case when dl.updated_at >= pg_catalog.now() - interval '120 seconds'
           then dl.updated_at else null end,
         st.expires_at
  from public.trip_share_tokens st
  join public.bookings b on b.id = st.booking_id
  left join lateral (
    select l.latitude,l.longitude,l.updated_at
    from public.driver_locations l
    where l.booking_id = b.id
    order by l.updated_at desc
    limit 1
  ) dl on true
  where p_share_token is not null
    and pg_catalog.length(p_share_token) = 64
    and st.token_hash = extensions.digest(pg_catalog.convert_to(p_share_token,'UTF8'),'sha256')
    and st.revoked_at is null
    and st.expires_at > pg_catalog.now()
    and b.status in ('accepted','arrived','in_progress');
$function$;

revoke all on function public.resolve_trip_share_link(text) from public, anon, authenticated;
grant execute on function public.resolve_trip_share_link(text) to anon, authenticated;

comment on table public.trip_security is
  'Private booking-bound pickup PIN hashes and verification state. Plaintext PINs are returned only to the passenger RPC.';
comment on table public.trip_emergency_contacts is
  'Private emergency-contact records. Contacts remain unverified until an approved verification provider is integrated.';
comment on table public.trip_share_tokens is
  'Stores hashes of expiring, revocable trip-share tokens; raw tokens are returned once at creation.';
),
  relationship text not null check (char_length(btrim(relationship)) between 2 and 40),
  verification_status text not null default 'unverified'
    check (verification_status in ('unverified','pending','verified')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, phone_e164)
);

create index if not exists trip_emergency_contacts_user_idx
  on public.trip_emergency_contacts(user_id, created_at desc);

-- Limit each account to three saved contacts; serialize concurrent inserts on
-- the owner's profile row so parallel requests cannot exceed the cap.
create or replace function public.timovo_limit_emergency_contacts()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare v_count integer;
begin
  perform 1 from public.profiles p where p.id = new.user_id for update;
  if not found then raise exception 'Account profile not found'; end if;
  select count(*)::integer into v_count
  from public.trip_emergency_contacts c where c.user_id = new.user_id;
  if v_count >= 3 then raise exception 'You can save up to three emergency contacts'; end if;
  return new;
end;
$function$;

revoke all on function public.timovo_limit_emergency_contacts() from public, anon, authenticated;
drop trigger if exists timovo_limit_emergency_contacts on public.trip_emergency_contacts;
create trigger timovo_limit_emergency_contacts
before insert on public.trip_emergency_contacts
for each row execute function public.timovo_limit_emergency_contacts();

create table if not exists public.trip_share_tokens (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  created_by uuid not null references public.profiles(id) on delete cascade,
  token_hash bytea not null unique,
  expires_at timestamptz not null,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  check (expires_at > created_at)
);

create index if not exists trip_share_tokens_booking_idx
  on public.trip_share_tokens(booking_id, expires_at desc);

alter table public.trip_security enable row level security;
alter table public.trip_emergency_contacts enable row level security;
alter table public.trip_share_tokens enable row level security;

-- No browser role receives direct SELECT on trip_security: even a hash of a
-- six-digit PIN is cheap to brute-force offline. Only the narrow RPCs may access it.

drop policy if exists "Users manage own emergency contacts" on public.trip_emergency_contacts;
create policy "Users manage own emergency contacts"
  on public.trip_emergency_contacts for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and verification_status = 'unverified');

drop policy if exists "Trip participants read own share tokens" on public.trip_share_tokens;
create policy "Trip participants read own share tokens"
  on public.trip_share_tokens for select to authenticated
  using (
    created_by = (select auth.uid())
    and exists (
      select 1 from public.bookings b
      where b.id = booking_id and (b.customer_id = (select auth.uid()) or b.driver_id = (select auth.uid()))
    )
  );

revoke all on public.trip_security from public, anon, authenticated;
revoke all on public.trip_emergency_contacts from anon, authenticated;
grant select, insert, update, delete on public.trip_emergency_contacts to authenticated;
revoke all on public.trip_share_tokens from anon, authenticated;
grant select on public.trip_share_tokens to authenticated;

create or replace function public.timovo_create_trip_security_on_accept()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status = 'accepted' and old.status is distinct from new.status then
    insert into public.trip_security(booking_id)
    values (new.id)
    on conflict (booking_id) do nothing;
  end if;
  return new;
end;
$function$;

revoke all on function public.timovo_create_trip_security_on_accept() from public, anon, authenticated;
drop trigger if exists timovo_create_trip_security_after_accept on public.bookings;
create trigger timovo_create_trip_security_after_accept
after update of status on public.bookings
for each row execute function public.timovo_create_trip_security_on_accept();

-- Passenger retrieves a fresh six-digit PIN. Refreshing the screen rotates the
-- PIN, so only the latest displayed code is valid. The database stores only a hash.
create or replace function public.customer_get_pickup_pin(p_booking_id uuid)
returns table (pickup_pin text, refreshed_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_pin text;
  v_random bytea;
  v_security public.trip_security%rowtype;
  v_now timestamptz := pg_catalog.now();
begin
  if v_uid is null then raise exception 'Sign in required'; end if;
  select * into v_booking from public.bookings
  where id = p_booking_id and customer_id = v_uid
  for update;
  if not found or v_booking.status not in ('accepted','arrived') then
    raise exception 'Pickup PIN is available only to the passenger on an accepted trip';
  end if;

  insert into public.trip_security(booking_id)
  values (p_booking_id) on conflict (booking_id) do nothing;

  select * into v_security from public.trip_security
  where booking_id = p_booking_id for update;
  if v_security.pickup_pin_verified_at is not null then
    raise exception 'The pickup PIN has already been verified for this trip';
  end if;

  v_random := extensions.gen_random_bytes(4);
  v_pin := pg_catalog.lpad((
    (pg_catalog.get_byte(v_random,0)::bigint * 16777216
     + pg_catalog.get_byte(v_random,1)::bigint * 65536
     + pg_catalog.get_byte(v_random,2)::bigint * 256
     + pg_catalog.get_byte(v_random,3)::bigint) % 1000000
  )::text,6,'0');

  update public.trip_security
  set pickup_pin_hash = extensions.digest(
        pg_catalog.convert_to(v_pin || ':' || p_booking_id::text,'UTF8'),'sha256'),
      pickup_pin_attempts = 0,
      pickup_pin_locked_until = null,
      pickup_pin_verified_at = null,
      updated_at = v_now
  where booking_id = p_booking_id;

  return query select v_pin, v_now;
end;
$function$;

revoke all on function public.customer_get_pickup_pin(uuid) from public, anon;
grant execute on function public.customer_get_pickup_pin(uuid) to authenticated;

-- Assigned driver verifies the current PIN. Five incorrect attempts lock
-- verification for fifteen minutes. The trip-start guard below is authoritative.
create or replace function public.driver_verify_pickup_pin(p_booking_id uuid, p_pickup_pin text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_security public.trip_security%rowtype;
  v_hash bytea;
begin
  if v_uid is null then raise exception 'Sign in required'; end if;
  if p_pickup_pin is null or p_pickup_pin !~ '^[0-9]{6}$' then
    raise exception 'Enter the six-digit passenger pickup PIN';
  end if;

  select * into v_booking from public.bookings
  where id = p_booking_id and driver_id = v_uid
  for update;
  if not found or v_booking.status <> 'arrived' then
    raise exception 'Only the assigned driver may verify the pickup PIN after recording arrival';
  end if;

  select * into v_security from public.trip_security
  where booking_id = p_booking_id for update;
  if not found or v_security.pickup_pin_hash is null then
    raise exception 'Ask the passenger to open their pickup PIN';
  end if;
  if v_security.pickup_pin_locked_until is not null
     and v_security.pickup_pin_locked_until > pg_catalog.now() then
    return pg_catalog.jsonb_build_object(
      'booking_id',p_booking_id,'verified',false,
      'locked_until',v_security.pickup_pin_locked_until,
      'attempts_remaining',0
    );
  end if;

  v_hash := extensions.digest(
    pg_catalog.convert_to(p_pickup_pin || ':' || p_booking_id::text,'UTF8'),'sha256'
  );

  if v_hash <> v_security.pickup_pin_hash then
    update public.trip_security
    set pickup_pin_attempts = least(pickup_pin_attempts + 1,5),
        pickup_pin_locked_until = case when pickup_pin_attempts + 1 >= 5
          then pg_catalog.now() + interval '15 minutes' else null end,
        updated_at = pg_catalog.now()
    where booking_id = p_booking_id;
    return pg_catalog.jsonb_build_object(
      'booking_id',p_booking_id,'verified',false,
      'attempts_remaining',greatest(0,4-v_security.pickup_pin_attempts),
      'locked_until',case when v_security.pickup_pin_attempts + 1 >= 5
        then pg_catalog.now() + interval '15 minutes' else null end
    );
  end if;

  update public.trip_security
  set pickup_pin_verified_at = pg_catalog.now(),
      pickup_pin_attempts = 0,
      pickup_pin_locked_until = null,
      updated_at = pg_catalog.now()
  where booking_id = p_booking_id;

  return pg_catalog.jsonb_build_object('booking_id',p_booking_id,'verified',true);
end;
$function$;

revoke all on function public.driver_verify_pickup_pin(uuid,text) from public, anon;
grant execute on function public.driver_verify_pickup_pin(uuid,text) to authenticated;

-- Enforce PIN verification for every newly protected trip, even if a client
-- attempts to update bookings directly instead of using the driver RPC.
create or replace function public.timovo_require_pickup_pin_before_trip_start()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status = 'in_progress' and old.status is distinct from new.status
     and exists (select 1 from public.trip_security s where s.booking_id = new.id)
     and not exists (
       select 1 from public.trip_security s
       where s.booking_id = new.id and s.pickup_pin_verified_at is not null
     ) then
    raise exception 'Verify the passenger pickup PIN before starting this trip';
  end if;
  return new;
end;
$function$;

revoke all on function public.timovo_require_pickup_pin_before_trip_start() from public, anon, authenticated;
drop trigger if exists timovo_require_pickup_pin_before_trip_start on public.bookings;
create trigger timovo_require_pickup_pin_before_trip_start
before update of status on public.bookings
for each row execute function public.timovo_require_pickup_pin_before_trip_start();

-- The caller must be a passenger or assigned driver. Token material is returned
-- once; only SHA-256 is stored. Tokens expire within two hours and can be revoked.
create or replace function public.create_trip_share_link(p_booking_id uuid, p_valid_minutes integer default 60)
returns table (share_token text, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_token text;
  v_expires timestamptz;
begin
  if v_uid is null then raise exception 'Sign in required'; end if;
  if p_valid_minutes is null or p_valid_minutes < 5 or p_valid_minutes > 120 then
    raise exception 'Share links must expire within 5 to 120 minutes';
  end if;
  select * into v_booking from public.bookings
  where id = p_booking_id
    and (customer_id = v_uid or driver_id = v_uid)
    and status in ('accepted','arrived','in_progress')
  for share;
  if not found then raise exception 'Only participants in an active trip can create a share link'; end if;

  -- Keep at most one active share link per participant and trip.
  update public.trip_share_tokens
  set revoked_at = pg_catalog.now()
  where booking_id = p_booking_id and created_by = v_uid and revoked_at is null;

  v_token := pg_catalog.encode(extensions.gen_random_bytes(32),'hex');
  v_expires := pg_catalog.now() + pg_catalog.make_interval(mins => p_valid_minutes);
  insert into public.trip_share_tokens(booking_id,created_by,token_hash,expires_at)
  values (p_booking_id,v_uid,extensions.digest(pg_catalog.convert_to(v_token,'UTF8'),'sha256'),v_expires);

  return query select v_token,v_expires;
end;
$function$;

revoke all on function public.create_trip_share_link(uuid,integer) from public, anon;
grant execute on function public.create_trip_share_link(uuid,integer) to authenticated;

create or replace function public.revoke_trip_share_link(p_share_token text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'Sign in required'; end if;
  if p_share_token is null or pg_catalog.length(p_share_token) <> 64 then
    raise exception 'Invalid trip-share token';
  end if;
  update public.trip_share_tokens
  set revoked_at = pg_catalog.now()
  where token_hash = extensions.digest(pg_catalog.convert_to(p_share_token,'UTF8'),'sha256')
    and created_by = v_uid and revoked_at is null;
  return found;
end;
$function$;

revoke all on function public.revoke_trip_share_link(text) from public, anon;
grant execute on function public.revoke_trip_share_link(text) to authenticated;

-- Public share resolution returns only trip state, city and rounded live position.
-- It never returns names, phone numbers, exact booking IDs or vehicle identifiers.
create or replace function public.resolve_trip_share_link(p_share_token text)
returns table (
  trip_status text,
  city text,
  approximate_latitude double precision,
  approximate_longitude double precision,
  location_updated_at timestamptz,
  expires_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $function$
  select b.status,
         b.city,
         case when dl.updated_at >= pg_catalog.now() - interval '120 seconds'
           then pg_catalog.round(dl.latitude::numeric,3)::double precision else null end,
         case when dl.updated_at >= pg_catalog.now() - interval '120 seconds'
           then pg_catalog.round(dl.longitude::numeric,3)::double precision else null end,
         case when dl.updated_at >= pg_catalog.now() - interval '120 seconds'
           then dl.updated_at else null end,
         st.expires_at
  from public.trip_share_tokens st
  join public.bookings b on b.id = st.booking_id
  left join lateral (
    select l.latitude,l.longitude,l.updated_at
    from public.driver_locations l
    where l.booking_id = b.id
    order by l.updated_at desc
    limit 1
  ) dl on true
  where p_share_token is not null
    and pg_catalog.length(p_share_token) = 64
    and st.token_hash = extensions.digest(pg_catalog.convert_to(p_share_token,'UTF8'),'sha256')
    and st.revoked_at is null
    and st.expires_at > pg_catalog.now()
    and b.status in ('accepted','arrived','in_progress');
$function$;

revoke all on function public.resolve_trip_share_link(text) from public, anon, authenticated;
grant execute on function public.resolve_trip_share_link(text) to anon, authenticated;

comment on table public.trip_security is
  'Private booking-bound pickup PIN hashes and verification state. Plaintext PINs are returned only to the passenger RPC.';
comment on table public.trip_emergency_contacts is
  'Private emergency-contact records. Contacts remain unverified until an approved verification provider is integrated.';
comment on table public.trip_share_tokens is
  'Stores hashes of expiring, revocable trip-share tokens; raw tokens are returned once at creation.';
