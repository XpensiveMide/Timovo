-- Revalidate motorcycle-parcel rider eligibility immediately before pickup.
-- Once a parcel has been collected, do not strand it because credentials expire
-- mid-delivery: the assigned rider may continue the handover and complete it.
create or replace function public.driver_update_parcel_delivery(
  p_booking_id uuid,
  p_next_status text,
  p_delivery_pin text default null
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_state private.parcel_delivery_state%rowtype;
  v_driver uuid:=auth.uid();
  v_attempts integer;
  v_booking public.bookings%rowtype;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active' using errcode='42501';
  end if;

  if v_driver is null or not exists(
    select 1 from public.drivers d
    where d.id=v_driver and d.verification_status='approved'
  ) then
    raise exception 'Approved driver account required' using errcode='42501';
  end if;

  select b.* into v_booking
  from public.bookings b
  where b.id=p_booking_id
    and b.driver_id=v_driver
    and b.service_type='express'
    and b.vehicle_type='Motorcycle'
  for update;

  if not found then
    raise exception 'Assigned parcel delivery not found' using errcode='42501';
  end if;

  select s.* into v_state
  from private.parcel_delivery_state s
  where s.booking_id=p_booking_id
  for update;

  if not found then
    raise exception 'Parcel delivery tracking is unavailable' using errcode='42501';
  end if;

  if p_next_status='picked_up' and v_state.delivery_status='rider_assigned' then
    if not public.driver_has_current_license(v_driver) then
      raise exception 'Your identity and current driver licence must remain approved before collecting a parcel.';
    end if;

    if not exists(
      select 1
      from public.vehicles v
      where v.id=v_booking.vehicle_id
        and v.driver_id=v_driver
        and lower(btrim(v.vehicle_type))='motorcycle'
        and v.verification_status='approved'
        and public.vehicle_has_current_documents(v.id)
    ) then
      raise exception 'An approved motorcycle with current registration, insurance and required safety documents is required before parcel pickup.';
    end if;

    if not private.timovo_service_area_dispatch_approved(
      v_booking.city,v_booking.state,'motorcycle_parcel'
    ) then
      raise exception 'Motorcycle parcel approval for this city is no longer current. Do not collect the parcel; contact TIMOVO support.';
    end if;

    update private.parcel_delivery_state
      set delivery_status='picked_up',picked_up_at=now(),updated_at=now()
    where booking_id=p_booking_id;

  elsif p_next_status='in_transit' and v_state.delivery_status='picked_up' then
    update private.parcel_delivery_state
      set delivery_status='in_transit',in_transit_at=now(),updated_at=now()
    where booking_id=p_booking_id;

  elsif p_next_status='delivered' and v_state.delivery_status in ('picked_up','in_transit') then
    if v_state.pin_attempts>=5 then
      return jsonb_build_object(
        'ok',false,'code','PIN_LOCKED',
        'message','Delivery PIN is locked after five failed attempts. Contact TIMOVO support.',
        'attemptsRemaining',0
      );
    end if;

    if p_delivery_pin is null
       or p_delivery_pin !~ '^[0-9]{6}$'
       or p_delivery_pin<>v_state.delivery_pin then
      update private.parcel_delivery_state
        set pin_attempts=least(pin_attempts+1,5),updated_at=now()
      where booking_id=p_booking_id
      returning pin_attempts into v_attempts;

      return jsonb_build_object(
        'ok',false,'code','PIN_MISMATCH',
        'message','Recipient delivery PIN does not match.',
        'attemptsRemaining',greatest(5-v_attempts,0)
      );
    end if;

    update private.parcel_delivery_state
      set delivery_status='delivered',delivered_at=now(),
          updated_at=now(),delivery_pin='******'
    where booking_id=p_booking_id;

  else
    raise exception 'Invalid parcel delivery status transition';
  end if;

  insert into private.parcel_delivery_events(booking_id,actor_id,event_type)
  values(p_booking_id,v_driver,p_next_status);

  select * into v_state
  from private.parcel_delivery_state
  where booking_id=p_booking_id;

  return jsonb_build_object(
    'ok',true,'status',v_state.delivery_status,
    'updatedAt',v_state.updated_at
  );
end;
$function$;
