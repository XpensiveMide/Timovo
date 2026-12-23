create table if not exists private.parcel_delivery_state (
 booking_id uuid primary key references public.bookings(id) on delete cascade,
 customer_id uuid not null references auth.users(id) on delete cascade,
 driver_id uuid references auth.users(id) on delete set null,
 delivery_status text not null default 'awaiting_rider' check (delivery_status in ('awaiting_rider','rider_assigned','picked_up','in_transit','delivered')),
 delivery_pin text not null,
 picked_up_at timestamptz,
 in_transit_at timestamptz,
 delivered_at timestamptz,
 updated_at timestamptz not null default now()
);
create table if not exists private.parcel_delivery_events (
 id uuid primary key default gen_random_uuid(),
 booking_id uuid not null references public.bookings(id) on delete cascade,
 actor_id uuid not null references auth.users(id),
 event_type text not null check (event_type in ('rider_assigned','picked_up','in_transit','delivered')),
 created_at timestamptz not null default now()
);
revoke all on private.parcel_delivery_state, private.parcel_delivery_events from public, anon, authenticated;
alter table private.parcel_delivery_state enable row level security;
alter table private.parcel_delivery_events enable row level security;
create or replace function private.initialize_parcel_delivery_state()
returns trigger language plpgsql security definer set search_path=''
as $$
declare v_driver uuid;
begin
 if not exists(select 1 from public.bookings b where b.id=new.booking_id and b.service_type='express' and b.vehicle_type='Motorcycle') then raise exception 'Parcel delivery state requires a motorcycle express booking'; end if;
 select b.driver_id into v_driver from public.bookings b where b.id=new.booking_id;
 insert into private.parcel_delivery_state(booking_id,customer_id,driver_id,delivery_pin,delivery_status)
 values(new.booking_id,new.customer_id,v_driver,lpad((floor(random()*1000000))::int::text,6,'0'),case when v_driver is null then 'awaiting_rider' else 'rider_assigned' end)
 on conflict(booking_id) do nothing;
 return new;
end $$;
drop trigger if exists initialize_parcel_delivery_state on public.booking_parcel_specs;
create trigger initialize_parcel_delivery_state after insert on public.booking_parcel_specs for each row execute function private.initialize_parcel_delivery_state();
create or replace function public.customer_get_parcel_delivery_status(p_booking_id uuid)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_state private.parcel_delivery_state%rowtype;
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active' using errcode='42501'; end if;
 select s.* into v_state from private.parcel_delivery_state s join public.bookings b on b.id=s.booking_id where s.booking_id=p_booking_id and b.customer_id=auth.uid();
 if not found then raise exception 'Parcel delivery not found' using errcode='42501'; end if;
 return jsonb_build_object('status',v_state.delivery_status,'deliveryPin',case when v_state.delivery_status in ('awaiting_rider','rider_assigned','picked_up','in_transit') then v_state.delivery_pin else null end,'pickedUpAt',v_state.picked_up_at,'inTransitAt',v_state.in_transit_at,'deliveredAt',v_state.delivered_at,'updatedAt',v_state.updated_at);
end $$;
create or replace function public.driver_update_parcel_delivery(p_booking_id uuid,p_next_status text,p_delivery_pin text default null)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_state private.parcel_delivery_state%rowtype; v_driver uuid:=auth.uid();
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active' using errcode='42501'; end if;
 if v_driver is null or not exists(select 1 from public.drivers d where d.id=v_driver and d.verification_status='approved') then raise exception 'Approved driver account required' using errcode='42501'; end if;
 select s.* into v_state from private.parcel_delivery_state s join public.bookings b on b.id=s.booking_id where s.booking_id=p_booking_id and b.driver_id=v_driver and b.service_type='express' and b.vehicle_type='Motorcycle' for update of s;
 if not found then raise exception 'Assigned parcel delivery not found' using errcode='42501'; end if;
 if p_next_status='picked_up' and v_state.delivery_status='rider_assigned' then
  update private.parcel_delivery_state set delivery_status='picked_up',picked_up_at=now(),updated_at=now() where booking_id=p_booking_id;
 elsif p_next_status='in_transit' and v_state.delivery_status='picked_up' then
  update private.parcel_delivery_state set delivery_status='in_transit',in_transit_at=now(),updated_at=now() where booking_id=p_booking_id;
 elsif p_next_status='delivered' and v_state.delivery_status in ('picked_up','in_transit') then
  if p_delivery_pin is null or p_delivery_pin !~ '^[0-9]{6}$' or p_delivery_pin<>v_state.delivery_pin then raise exception 'Recipient delivery PIN does not match'; end if;
  update private.parcel_delivery_state set delivery_status='delivered',delivered_at=now(),updated_at=now(),delivery_pin='******' where booking_id=p_booking_id;
 else raise exception 'Invalid parcel delivery status transition'; end if;
 insert into private.parcel_delivery_events(booking_id,actor_id,event_type) values(p_booking_id,v_driver,p_next_status);
 select * into v_state from private.parcel_delivery_state where booking_id=p_booking_id;
 return jsonb_build_object('status',v_state.delivery_status,'updatedAt',v_state.updated_at);
end $$;
create or replace function private.sync_parcel_delivery_assignment()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
 if new.service_type='express' and new.vehicle_type='Motorcycle' then
  update private.parcel_delivery_state set driver_id=new.driver_id,delivery_status=case when new.driver_id is null then 'awaiting_rider' when delivery_status='awaiting_rider' then 'rider_assigned' else delivery_status end,updated_at=now()
  where booking_id=new.id and delivery_status in ('awaiting_rider','rider_assigned');
  if new.driver_id is not null and old.driver_id is distinct from new.driver_id then insert into private.parcel_delivery_events(booking_id,actor_id,event_type) values(new.id,coalesce(auth.uid(),new.driver_id),'rider_assigned'); end if;
 end if;
 return new;
end $$;
drop trigger if exists sync_parcel_delivery_assignment on public.bookings;
create trigger sync_parcel_delivery_assignment after update of driver_id on public.bookings for each row execute function private.sync_parcel_delivery_assignment();
revoke all on function public.customer_get_parcel_delivery_status(uuid) from public,anon;
grant execute on function public.customer_get_parcel_delivery_status(uuid) to authenticated;
revoke all on function public.driver_update_parcel_delivery(uuid,text,text) from public,anon;
grant execute on function public.driver_update_parcel_delivery(uuid,text,text) to authenticated;
