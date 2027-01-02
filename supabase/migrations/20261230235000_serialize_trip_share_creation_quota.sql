-- Serialize trip-share creation per passenger before enforcing the 24-hour quota.
-- Without this lock, simultaneous requests for different bookings could both
-- observe a count below 20 and exceed the intended daily limit.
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

  -- Transaction-scoped, per-passenger serialization also covers different
  -- bookings. Hash collisions only serialize unrelated users; they do not
  -- weaken the quota.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_user::text, 0)
  );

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
