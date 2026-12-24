-- Release parcel evidence to trip participants only after recipient-confirmed delivery.
-- The assigned driver must record a recipient-handover photo before the PIN can
-- complete delivery. Passenger access is via a short-lived signed Storage URL.
begin;

-- Supabase installs pgcrypto in the extensions schema. The original function
-- had an empty search_path but called gen_random_bytes without qualification,
-- which prevented every new parcel booking from creating its delivery PIN.
create or replace function private.initialize_parcel_delivery_state()
returns trigger
language plpgsql
security definer
set search_path=''
as $$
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
  from public.bookings b
  where b.id=new.booking_id;

  v_pin:=lpad(
    ((('x'||substr(encode(extensions.gen_random_bytes(4),'hex'),1,8))::bit(32)::bigint % 1000000))::text,
    6,'0'
  );

  insert into private.parcel_delivery_state(
    booking_id,customer_id,driver_id,delivery_pin,delivery_status
  )
  values(
    new.booking_id,new.customer_id,v_driver,v_pin,
    case when v_driver is null then 'awaiting_rider' else 'rider_assigned' end
  )
  on conflict(booking_id) do nothing;

  return new;
end
$$;

-- Keep private delivery-state rows inaccessible to client roles. A narrowly
-- scoped SECURITY DEFINER predicate exposes only the delivered/participant
-- decision needed by the evidence RLS policies.
create or replace function private.timovo_parcel_delivery_participant_can_view(p_booking_id uuid)
returns boolean
language sql
stable
security definer
set search_path=''
as $$
  select private.timovo_session_is_active()
    and exists (
      select 1
      from public.bookings b
      join private.parcel_delivery_state s on s.booking_id=b.id
      where b.id=p_booking_id
        and s.delivery_status='delivered'
        and (b.customer_id=auth.uid() or b.driver_id=auth.uid())
    );
$$;

revoke all on function private.timovo_parcel_delivery_participant_can_view(uuid) from public,anon;
grant execute on function private.timovo_parcel_delivery_participant_can_view(uuid) to authenticated;

drop policy if exists parcel_evidence_participants_read on public.parcel_delivery_evidence;
create policy parcel_evidence_participants_read
on public.parcel_delivery_evidence
for select to authenticated
using (
  private.timovo_parcel_delivery_participant_can_view(booking_id)
);

drop policy if exists parcel_evidence_storage_participant_read on storage.objects;
create policy parcel_evidence_storage_participant_read
on storage.objects
for select to authenticated
using (
  bucket_id='parcel-delivery-evidence'
  and private.timovo_session_is_active()
  and exists (
    select 1
    from public.parcel_delivery_evidence e
    where e.object_path=storage.objects.name
      and private.timovo_parcel_delivery_participant_can_view(e.booking_id)
  )
);

create or replace function public.driver_update_parcel_delivery(
  p_booking_id uuid,
  p_next_status text,
  p_delivery_pin text default null
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare
  v_state private.parcel_delivery_state%rowtype;
  v_driver uuid:=auth.uid();
  v_attempts integer;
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

  select s.* into v_state
  from private.parcel_delivery_state s
  join public.bookings b on b.id=s.booking_id
  where s.booking_id=p_booking_id
    and b.driver_id=v_driver
    and b.service_type='express'
    and b.vehicle_type='Motorcycle'
  for update of s;

  if not found then
    raise exception 'Assigned parcel delivery not found' using errcode='42501';
  end if;

  if p_next_status='picked_up' and v_state.delivery_status='rider_assigned' then
    update private.parcel_delivery_state
      set delivery_status='picked_up',picked_up_at=now(),updated_at=now()
      where booking_id=p_booking_id;
  elsif p_next_status='in_transit' and v_state.delivery_status='picked_up' then
    update private.parcel_delivery_state
      set delivery_status='in_transit',in_transit_at=now(),updated_at=now()
      where booking_id=p_booking_id;
  elsif p_next_status='delivered' and v_state.delivery_status in ('picked_up','in_transit') then
    if not exists(
      select 1
      from public.parcel_delivery_evidence e
      join storage.objects o
        on o.bucket_id='parcel-delivery-evidence'
       and o.name=e.object_path
       and o.owner_id=v_driver::text
      where e.booking_id=p_booking_id
        and e.uploaded_by=v_driver
        and e.evidence_type='recipient_handover'
    ) then
      return jsonb_build_object(
        'ok',false,'code','PROOF_REQUIRED',
        'message','Upload recipient handover proof before confirming delivery.'
      );
    end if;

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
end
$$;

revoke all on function public.driver_update_parcel_delivery(uuid,text,text) from public,anon;
grant execute on function public.driver_update_parcel_delivery(uuid,text,text) to authenticated;

commit;
