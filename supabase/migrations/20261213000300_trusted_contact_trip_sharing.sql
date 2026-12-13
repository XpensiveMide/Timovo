-- TIMOVO trusted-contact trip sharing.
-- High-entropy bearer token, stored only as a hash, with passenger revocation.

begin;

create table if not exists public.trip_share_links (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  token_hash text not null unique,
  created_at timestamptz not null default pg_catalog.now(),
  expires_at timestamptz not null,
  revoked_at timestamptz,
  last_accessed_at timestamptz,
  access_count integer not null default 0 check (access_count >= 0),
  constraint trip_share_expiry_after_creation check (expires_at > created_at)
);

create index if not exists trip_share_links_owner_booking_idx
  on public.trip_share_links(customer_id, booking_id, created_at desc);

alter table public.trip_share_links enable row level security;
revoke all on public.trip_share_links from public, anon, authenticated;

create or replace function public.customer_create_trip_share_link(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_customer_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_token text;
  v_share_id uuid;
  v_expires_at timestamptz;
begin
  if v_customer_id is null then
    raise exception 'Sign in as the passenger for this trip';
  end if;

  select * into v_booking
  from public.bookings
  where id = p_booking_id
  for update;

  if not found or v_booking.customer_id is distinct from v_customer_id
     or v_booking.driver_id is null
     or (v_booking.status is distinct from 'accepted'
         and v_booking.status is distinct from 'arrived'
         and v_booking.status is distinct from 'in_progress') then
    raise exception 'Trip sharing is available only for your assigned active trip';
  end if;

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  v_expires_at := pg_catalog.now() + interval '12 hours';

  insert into public.trip_share_links(
    booking_id, customer_id, token_hash, expires_at
  )
  values (
    p_booking_id, v_customer_id,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    v_expires_at
  )
  returning id into v_share_id;

  return jsonb_build_object(
    'share_id', v_share_id,
    'share_token', v_token,
    'expires_at', v_expires_at
  );
end;
$function$;

create or replace function public.customer_list_trip_share_links(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_customer_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_links jsonb;
begin
  if v_customer_id is null then
    raise exception 'Sign in as the passenger for this trip';
  end if;

  select * into v_booking from public.bookings
  where id = p_booking_id and customer_id = v_customer_id;

  if not found then
    raise exception 'This trip does not belong to your account';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', l.id, 'created_at', l.created_at,
    'expires_at', l.expires_at, 'revoked_at', l.revoked_at
  ) order by l.created_at desc), '[]'::jsonb)
  into v_links
  from public.trip_share_links l
  where l.booking_id = p_booking_id and l.customer_id = v_customer_id;

  return v_links;
end;
$function$;

create or replace function public.customer_revoke_trip_share_link(p_share_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_customer_id uuid := auth.uid();
  v_updated integer;
begin
  if v_customer_id is null then
    raise exception 'Sign in as the passenger who created this trip link';
  end if;

  update public.trip_share_links
  set revoked_at = pg_catalog.now()
  where id = p_share_id
    and customer_id = v_customer_id
    and revoked_at is null;

  get diagnostics v_updated = row_count;
  return jsonb_build_object('revoked', v_updated = 1);
end;
$function$;

create or replace function public.public_get_shared_trip_status(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_share public.trip_share_links%rowtype;
  v_booking public.bookings%rowtype;
  v_driver_name text;
  v_vehicle jsonb;
  v_live_location jsonb;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then
    return jsonb_build_object('available', false, 'message', 'This trip link is invalid or unavailable');
  end if;

  select * into v_share
  from public.trip_share_links
  where token_hash = encode(extensions.digest(p_token, 'sha256'), 'hex')
  for update;

  if not found or v_share.revoked_at is not null or v_share.expires_at <= pg_catalog.now() then
    return jsonb_build_object('available', false, 'message', 'This trip link has expired or was revoked');
  end if;

  select * into v_booking
  from public.bookings
  where id = v_share.booking_id;

  if not found or v_booking.customer_id is distinct from v_share.customer_id
     or v_booking.driver_id is null
     or (v_booking.status is distinct from 'accepted'
         and v_booking.status is distinct from 'arrived'
         and v_booking.status is distinct from 'in_progress'
         and v_booking.status is distinct from 'completed') then
    return jsonb_build_object('available', false, 'message', 'Trip details are no longer available');
  end if;

  select p.full_name into v_driver_name
  from public.profiles p
  join public.drivers d on d.id = p.id
  where p.id = v_booking.driver_id
    and d.verification_status = 'approved'
    and public.driver_has_current_license(d.id);

  select jsonb_build_object(
    'make', v.make, 'model', v.model, 'color', v.color,
    'plate_number', v.plate_number, 'vehicle_type', v.vehicle_type
  ) into v_vehicle
  from public.vehicles v
  where v.driver_id = v_booking.driver_id
    and v.verification_status = 'approved'
    and public.vehicle_has_current_documents(v.id)
  order by v.verified_at desc nulls last, v.created_at desc
  limit 1;

  -- Share only an approximate, fresh booking-specific location while the
  -- assigned driver has explicitly enabled location sharing for this trip.
  if v_booking.status = 'in_progress' then
    select jsonb_build_object(
      'latitude', round(dl.latitude::numeric, 3)::double precision,
      'longitude', round(dl.longitude::numeric, 3)::double precision,
      'updated_at', dl.updated_at
    ) into v_live_location
    from public.driver_locations dl
    where dl.booking_id = v_booking.id
      and dl.driver_id = v_booking.driver_id
      and dl.updated_at >= pg_catalog.now() - interval '90 seconds'
    order by dl.updated_at desc
    limit 1;
  end if;

  update public.trip_share_links
  set last_accessed_at = pg_catalog.now(),
      access_count = access_count + 1
  where id = v_share.id;

  return jsonb_build_object(
    'available', true,
    'service_type', v_booking.service_type,
    'driver_name', nullif(split_part(pg_catalog.btrim(coalesce(v_driver_name,'')), ' ', 1), ''),
    'verified_vehicle', coalesce(v_vehicle, 'null'::jsonb),
    'live_location', coalesce(v_live_location, 'null'::jsonb),
    'pickup', v_booking.pickup,
    'destination', v_booking.destination,
    'city', v_booking.city,
    'state', v_booking.state,
    'status', v_booking.status,
    'scheduled_at', v_booking.scheduled_at,
    'driver_arrived_at', v_booking.driver_arrived_at,
    'trip_started_at', v_booking.trip_started_at,
    'trip_completed_at', v_booking.trip_completed_at,
    'updated_at', pg_catalog.now(),
    'expires_at', v_share.expires_at
  );
end;
$function$;

revoke all on function public.customer_create_trip_share_link(uuid) from public, anon;
revoke all on function public.customer_revoke_trip_share_link(uuid) from public, anon;
revoke all on function public.customer_list_trip_share_links(uuid) from public, anon;
revoke all on function public.public_get_shared_trip_status(text) from public;
grant execute on function public.customer_create_trip_share_link(uuid) to authenticated;
grant execute on function public.customer_revoke_trip_share_link(uuid) to authenticated;
grant execute on function public.customer_list_trip_share_links(uuid) to authenticated;
grant execute on function public.public_get_shared_trip_status(text) to anon, authenticated;

comment on table public.trip_share_links is
  'Private passenger-controlled trip share tokens. Only token hashes are stored; links expire and can be revoked.';

commit;
