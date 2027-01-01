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
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode = '42501';
  end if;

  if v_user is null then
    raise exception 'Sign in as the passenger to view this pickup code' using errcode = '42501';
  end if;

  if exists (select 1 from public.admin_users a where a.user_id = v_user)
     or exists (select 1 from public.drivers d where d.id = v_user) then
    raise exception 'Only passenger accounts can view a pickup code' using errcode = '42501';
  end if;

  select c.pickup_code into v_code
  from private.timovo_booking_pickup_codes c
  join public.bookings b on b.id = c.booking_id
  join public.drivers d on d.id = b.driver_id
  join public.vehicles v on v.id = b.vehicle_id and v.driver_id = d.id
  where b.id = p_booking_id
    and b.customer_id = v_user
    and c.customer_id = v_user
    and c.driver_id = b.driver_id
    and b.status = 'arrived'
    and d.verification_status = 'approved'
    and public.driver_has_current_license(d.id)
    and v.verification_status = 'approved'
    and public.vehicle_has_current_documents(v.id);

  if v_code is null then
    raise exception 'The pickup code is available only after your approved driver and vehicle are confirmed at pickup' using errcode = 'P0002';
  end if;

  return pg_catalog.jsonb_build_object(
    'booking_id', p_booking_id,
    'pickup_code', v_code
  );
end;
$function$;