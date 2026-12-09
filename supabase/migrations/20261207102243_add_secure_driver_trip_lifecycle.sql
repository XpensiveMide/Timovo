alter table public.bookings
  add column if not exists driver_arrived_at timestamptz,
  add column if not exists trip_started_at timestamptz,
  add column if not exists trip_completed_at timestamptz;

alter table public.bookings drop constraint if exists bookings_status_check;
alter table public.bookings add constraint bookings_status_check
  check (status = any (array['pending','accepted','arrived','in_progress','completed','cancelled']::text[]));

create or replace function public.driver_update_trip_status(p_booking_id uuid, p_next_status text)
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
  if p_next_status not in ('arrived','in_progress','completed') then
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

  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  if p_next_status = 'arrived' then
    update public.bookings set status='arrived', driver_arrived_at=pg_catalog.now()
    where id=p_booking_id;
  elsif p_next_status = 'in_progress' then
    update public.bookings set status='in_progress', trip_started_at=pg_catalog.now()
    where id=p_booking_id;
  else
    update public.bookings set status='completed', trip_completed_at=pg_catalog.now()
    where id=p_booking_id;
  end if;

  return jsonb_build_object('booking_id',p_booking_id,'status',p_next_status);
end;
$function$;

revoke all on function public.driver_update_trip_status(uuid,text) from public, anon;
grant execute on function public.driver_update_trip_status(uuid,text) to authenticated;

