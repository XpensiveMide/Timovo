-- Expose a minimal, participant-scoped parcel event timeline.
-- No recipient PIN, private evidence path, or actor identity is returned.
begin;

create or replace function public.customer_get_parcel_delivery_tracking(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_state private.parcel_delivery_state%rowtype;
  v_events jsonb;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active' using errcode = '42501';
  end if;
  if auth.uid() is null
     or exists(select 1 from public.admin_users a where a.user_id = auth.uid()) then
    raise exception 'Passenger account required' using errcode = '42501';
  end if;

  select s.* into v_state
  from private.parcel_delivery_state s
  join public.bookings b on b.id = s.booking_id
  where s.booking_id = p_booking_id
    and b.customer_id = auth.uid()
    and b.service_type = 'express'
    and b.vehicle_type = 'Motorcycle';

  if not found then
    raise exception 'Parcel delivery not found' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(
    jsonb_build_object('event', e.event_type, 'at', e.created_at)
    order by e.created_at asc, e.id asc
  ), '[]'::jsonb)
  into v_events
  from private.parcel_delivery_events e
  where e.booking_id = p_booking_id;

  return jsonb_build_object(
    'status', v_state.delivery_status,
    'updatedAt', v_state.updated_at,
    'pickedUpAt', v_state.picked_up_at,
    'inTransitAt', v_state.in_transit_at,
    'deliveredAt', v_state.delivered_at,
    'events', v_events
  );
end;
$function$;

create or replace function public.rider_get_parcel_delivery_tracking(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_state private.parcel_delivery_state%rowtype;
  v_events jsonb;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active' using errcode = '42501';
  end if;
  if auth.uid() is null
     or exists(select 1 from public.admin_users a where a.user_id = auth.uid())
     or not exists(select 1 from public.drivers d where d.id = auth.uid() and d.verification_status = 'approved') then
    raise exception 'Approved assigned rider account required' using errcode = '42501';
  end if;

  select s.* into v_state
  from private.parcel_delivery_state s
  join public.bookings b on b.id = s.booking_id
  where s.booking_id = p_booking_id
    and s.driver_id = auth.uid()
    and b.driver_id = auth.uid()
    and b.service_type = 'express'
    and b.vehicle_type = 'Motorcycle';

  if not found then
    raise exception 'Assigned parcel delivery not found' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(
    jsonb_build_object('event', e.event_type, 'at', e.created_at)
    order by e.created_at asc, e.id asc
  ), '[]'::jsonb)
  into v_events
  from private.parcel_delivery_events e
  where e.booking_id = p_booking_id;

  return jsonb_build_object(
    'status', v_state.delivery_status,
    'updatedAt', v_state.updated_at,
    'pickedUpAt', v_state.picked_up_at,
    'inTransitAt', v_state.in_transit_at,
    'deliveredAt', v_state.delivered_at,
    'events', v_events
  );
end;
$function$;

revoke all on function public.customer_get_parcel_delivery_tracking(uuid) from public, anon;
revoke all on function public.rider_get_parcel_delivery_tracking(uuid) from public, anon;
grant execute on function public.customer_get_parcel_delivery_tracking(uuid) to authenticated;
grant execute on function public.rider_get_parcel_delivery_tracking(uuid) to authenticated;

comment on function public.customer_get_parcel_delivery_tracking(uuid) is
  'Returns parcel delivery event timestamps only to the booking passenger; never returns recipient PIN or private evidence metadata.';
comment on function public.rider_get_parcel_delivery_tracking(uuid) is
  'Returns parcel delivery event timestamps only to the currently assigned approved rider; never returns recipient PIN or private evidence metadata.';

commit;
