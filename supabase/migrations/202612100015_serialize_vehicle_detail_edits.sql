-- Serialize driver vehicle-detail edits with offer acceptance and admin review.
-- Apply only after the vehicle foundation and admin MFA migrations.
-- Client updates to vehicles are routed through this SECURITY DEFINER RPC so
-- every edit follows the shared driver -> vehicle lock order.

begin;

create or replace function public.driver_update_vehicle_details(
  p_vehicle_id uuid,
  p_color text,
  p_make text,
  p_model text,
  p_plate_number text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_vehicle public.vehicles%rowtype;
begin
  if v_driver_id is null then
    raise exception 'You must be signed in to update a vehicle';
  end if;

  if p_vehicle_id is null
    or nullif(btrim(p_color), '') is null
    or nullif(btrim(p_make), '') is null
    or nullif(btrim(p_model), '') is null
    or nullif(btrim(p_plate_number), '') is null then
    raise exception 'Complete the vehicle colour, make, model and plate number';
  end if;

  if length(btrim(p_color)) > 40
    or length(btrim(p_make)) > 100
    or length(btrim(p_model)) > 100
    or length(btrim(p_plate_number)) > 100 then
    raise exception 'One or more vehicle details exceed the allowed length';
  end if;

  -- Match offer acceptance and admin review: driver first, then vehicle.
  perform 1
  from public.drivers d
  where d.id = v_driver_id
  for update;

  if not found then
    raise exception 'Driver account not found';
  end if;

  select *
  into v_vehicle
  from public.vehicles v
  where v.id = p_vehicle_id
    and v.driver_id = v_driver_id
  for update;

  if not found then
    raise exception 'This vehicle does not belong to your driver account';
  end if;

  if exists (
    select 1
    from public.bookings b
    where b.vehicle_id = p_vehicle_id
      and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'Vehicle details cannot be changed during an active trip';
  end if;

  update public.vehicles
  set color = btrim(p_color),
      make = btrim(p_make),
      model = btrim(p_model),
      plate_number = btrim(p_plate_number)
  where id = p_vehicle_id
    and driver_id = v_driver_id
  returning * into v_vehicle;

  return jsonb_build_object(
    'vehicle_id', v_vehicle.id,
    'color', v_vehicle.color,
    'make', v_vehicle.make,
    'model', v_vehicle.model,
    'plate_number', v_vehicle.plate_number,
    'verification_status', v_vehicle.verification_status,
    'is_available', (
      select d.is_available
      from public.drivers d
      where d.id = v_driver_id
    )
  );
end;
$function$;

revoke all on function public.driver_update_vehicle_details(uuid,text,text,text,text)
  from public, anon;
grant execute on function public.driver_update_vehicle_details(uuid,text,text,text,text)
  to authenticated;

-- No browser client may update vehicle rows directly. Inserts remain available
-- under the existing own-driver RLS policy; privileged reviews use admin RPCs.
revoke update on public.vehicles from public, anon, authenticated;

commit;
