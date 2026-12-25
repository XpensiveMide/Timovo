-- Keep the parcel PIN generator compatible with SECURITY DEFINER's empty search_path.
-- pgcrypto exposes gen_random_bytes in the extensions schema on Supabase.
create or replace function private.initialize_parcel_delivery_state()
returns trigger
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_driver uuid;
  v_pin text;
begin
  if not exists(
    select 1 from public.bookings b
    where b.id=new.booking_id
      and b.service_type='express'
      and b.vehicle_type='Motorcycle'
  ) then
    raise exception 'Parcel delivery state requires a motorcycle express booking';
  end if;

  select b.driver_id into v_driver
  from public.bookings b where b.id=new.booking_id;

  v_pin:=lpad(
    ((('x'||encode(extensions.gen_random_bytes(4),'hex'))::bit(32)::bigint % 1000000))::text,
    6,'0'
  );

  insert into private.parcel_delivery_state(
    booking_id,customer_id,driver_id,delivery_pin,delivery_status
  ) values(
    new.booking_id,new.customer_id,v_driver,v_pin,
    case when v_driver is null then 'awaiting_rider' else 'rider_assigned' end
  )
  on conflict(booking_id) do nothing;

  return new;
end
$function$;

revoke all on function private.initialize_parcel_delivery_state() from public,anon,authenticated;
