-- Expiring, revocable, tokenized live-trip sharing.
create table if not exists private.timovo_trip_share_tokens (
  id uuid primary key default pg_catalog.gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  token_hash bytea not null unique,
  created_at timestamptz not null default pg_catalog.now(),
  expires_at timestamptz not null,
  revoked_at timestamptz,
  constraint timovo_trip_share_expiry check (expires_at > created_at)
);
create index if not exists timovo_trip_share_booking_idx
  on private.timovo_trip_share_tokens(booking_id, created_at desc);
create index if not exists timovo_trip_share_owner_idx
  on private.timovo_trip_share_tokens(customer_id, created_at desc);

alter table private.timovo_trip_share_tokens enable row level security;
revoke all on table private.timovo_trip_share_tokens from public, anon, authenticated;

create or replace function public.create_my_trip_share(
  p_booking_id uuid,
  p_duration_minutes integer default 60
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_token text;
  v_expiry timestamptz;
  v_id uuid;
  v_recent integer;
begin
  if v_user is null then
    raise exception 'Sign in as the passenger to share a trip' using errcode = '42501';
  end if;
  if p_duration_minutes is null or p_duration_minutes < 15 or p_duration_minutes > 120 then
    raise exception 'Choose a sharing duration between 15 and 120 minutes';
  end if;

  select * into v_booking
  from public.bookings b
  where b.id = p_booking_id and b.customer_id = v_user
  for update;

  if not found or v_booking.status not in ('accepted','arrived','in_progress') or v_booking.driver_id is null then
    raise exception 'Live sharing is available only for your assigned active trip' using errcode = 'P0002';
  end if;

  select count(*)::integer into v_recent
  from private.timovo_trip_share_tokens t
  where t.customer_id = v_user
    and t.created_at > pg_catalog.now() - interval '24 hours';
  if v_recent >= 20 then
    raise exception 'You have reached the daily limit for creating trip links';
  end if;

  update private.timovo_trip_share_tokens
  set revoked_at = pg_catalog.now()
  where booking_id = p_booking_id and revoked_at is null;

  v_token := pg_catalog.encode(extensions.gen_random_bytes(32),'hex');
  v_expiry := pg_catalog.now() + pg_catalog.make_interval(mins => p_duration_minutes);

  insert into private.timovo_trip_share_tokens(booking_id,customer_id,token_hash,expires_at)
  values(p_booking_id,v_user,extensions.digest(v_token,'sha256'),v_expiry)
  returning id into v_id;

  return pg_catalog.jsonb_build_object(
    'share_id',v_id,
    'token',v_token,
    'expires_at',v_expiry,
    'duration_minutes',p_duration_minutes
  );
end;
$function$;

create or replace function public.get_my_trip_share_status(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := auth.uid();
  v_share record;
begin
  if v_user is null then
    raise exception 'Sign in to check your trip sharing link' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.bookings b
    where b.id = p_booking_id and b.customer_id = v_user
  ) then
    raise exception 'Trip not found for this passenger account' using errcode = 'P0002';
  end if;

  select t.id,t.expires_at into v_share
  from private.timovo_trip_share_tokens t
  join public.bookings b on b.id=t.booking_id
  where t.booking_id=p_booking_id
    and t.customer_id=v_user
    and t.revoked_at is null
    and t.expires_at>pg_catalog.now()
    and b.status in ('accepted','arrived','in_progress')
  order by t.created_at desc
  limit 1;

  if not found then
    return pg_catalog.jsonb_build_object('active',false);
  end if;
  return pg_catalog.jsonb_build_object('active',true,'share_id',v_share.id,'expires_at',v_share.expires_at);
end;
$function$;

create or replace function public.revoke_my_trip_share(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := auth.uid();
  v_count integer;
begin
  if v_user is null then
    raise exception 'Sign in to stop trip sharing' using errcode = '42501';
  end if;

  update private.timovo_trip_share_tokens t
  set revoked_at=pg_catalog.now()
  where t.booking_id=p_booking_id
    and t.customer_id=v_user
    and t.revoked_at is null;

  get diagnostics v_count = row_count;
  return pg_catalog.jsonb_build_object('revoked',v_count>0);
end;
$function$;

create or replace function public.get_public_trip_share(p_token text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_share record;
  v_location record;
  v_location_fresh boolean := false;
begin
  if p_token is null or p_token !~ '^[a-f0-9]{64}$' then
    return pg_catalog.jsonb_build_object('valid',false,'message','This trip link is invalid or has expired.');
  end if;

  select b.id,b.pickup,b.destination,b.city,b.state,b.status,b.service_type,b.vehicle_type,
         b.scheduled_at,t.expires_at
  into v_share
  from private.timovo_trip_share_tokens t
  join public.bookings b on b.id=t.booking_id
  where t.token_hash=extensions.digest(p_token,'sha256')
    and t.revoked_at is null
    and t.expires_at>pg_catalog.now()
    and b.status in ('accepted','arrived','in_progress')
  limit 1;

  if not found then
    return pg_catalog.jsonb_build_object('valid',false,'message','This trip link has expired, was stopped by the passenger, or the trip has ended.');
  end if;

  select l.latitude,l.longitude,l.accuracy_m,l.updated_at
  into v_location
  from public.driver_locations l
  where l.booking_id=v_share.id
    and l.latitude between -90 and 90
    and l.longitude between -180 and 180
  order by l.updated_at desc
  limit 1;

  if found and v_location.updated_at >= pg_catalog.now() - interval '120 seconds'
     and v_location.updated_at <= pg_catalog.now() + interval '30 seconds' then
    v_location_fresh := true;
  end if;

  return pg_catalog.jsonb_build_object(
    'valid',true,
    'trip',pg_catalog.jsonb_build_object(
      'reference',pg_catalog.upper(pg_catalog.left(v_share.id::text,8)),
      'pickup',v_share.pickup,
      'destination',v_share.destination,
      'city',v_share.city,
      'state',v_share.state,
      'status',v_share.status,
      'service_type',v_share.service_type,
      'vehicle_type',v_share.vehicle_type,
      'scheduled_at',v_share.scheduled_at,
      'expires_at',v_share.expires_at
    ),
    'location',case when v_location_fresh then pg_catalog.jsonb_build_object(
      'latitude',v_location.latitude,
      'longitude',v_location.longitude,
      'accuracy_m',v_location.accuracy_m,
      'updated_at',v_location.updated_at
    ) else null end,
    'location_fresh',v_location_fresh,
    'location_message',case when v_location_fresh then 'Recent driver location' else 'No recent location update. The map will refresh when the driver sends another update.' end
  );
end;
$function$;

revoke all on function public.create_my_trip_share(uuid,integer) from public,anon;
revoke all on function public.get_my_trip_share_status(uuid) from public,anon;
revoke all on function public.revoke_my_trip_share(uuid) from public,anon;
revoke all on function public.get_public_trip_share(text) from public;
grant execute on function public.create_my_trip_share(uuid,integer) to authenticated;
grant execute on function public.get_my_trip_share_status(uuid) to authenticated;
grant execute on function public.revoke_my_trip_share(uuid) to authenticated;
grant execute on function public.get_public_trip_share(text) to anon,authenticated;
