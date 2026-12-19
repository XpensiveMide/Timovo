-- Record selected application security events without copying user content or PII.
-- Events are private, append-only from application roles, and reviewed by MFA admins.
create table if not exists private.timovo_security_events (
  id bigint generated always as identity primary key,
  event_type text not null check (event_type in (
    'booking_cancelled','driver_offer_created','refund_requested','vehicle_review_decided'
  )),
  actor_id uuid,
  actor_role text not null check (actor_role in ('passenger','driver','admin','system','unknown')),
  target_id uuid,
  severity text not null default 'info' check (severity in ('info','review')),
  created_at timestamptz not null default now()
);

create index if not exists timovo_security_events_created_idx
  on private.timovo_security_events (created_at desc);
create index if not exists timovo_security_events_actor_type_idx
  on private.timovo_security_events (actor_id,event_type,created_at desc);

alter table private.timovo_security_events enable row level security;
revoke all on table private.timovo_security_events from public, anon, authenticated;
revoke all on sequence private.timovo_security_events_id_seq from public, anon, authenticated;

create or replace function private.capture_timovo_security_event()
returns trigger
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_actor uuid;
  v_target uuid;
  v_type text;
  v_role text := 'unknown';
  v_severity text := 'info';
  v_recent integer := 0;
begin
  if tg_table_name = 'bookings' then
    if tg_op <> 'UPDATE' or new.status is not distinct from old.status or new.status <> 'cancelled' then
      return new;
    end if;
    v_type := 'booking_cancelled';
    v_actor := coalesce(new.cancelled_by, auth.uid());
    v_target := new.id;
    if v_actor is not null and v_actor = new.driver_id then v_role := 'driver';
    elsif v_actor is not null then v_role := 'passenger';
    else v_role := 'system'; end if;
    if v_actor is not null then
      select count(*) into v_recent from private.timovo_security_events
      where actor_id=v_actor and event_type=v_type and created_at >= now()-interval '15 minutes';
      if v_recent >= 3 then v_severity := 'review'; end if;
    end if;
  elsif tg_table_name = 'driver_offers' then
    if tg_op <> 'INSERT' then return new; end if;
    v_type := 'driver_offer_created';
    v_actor := new.driver_id;
    v_target := new.booking_id;
    v_role := case when v_actor is null then 'unknown' else 'driver' end;
    if v_actor is not null then
      select count(*) into v_recent from private.timovo_security_events
      where actor_id=v_actor and event_type=v_type and created_at >= now()-interval '5 minutes';
      if v_recent >= 9 then v_severity := 'review'; end if;
    end if;
  elsif tg_table_name = 'trip_refund_requests' then
    if tg_op <> 'INSERT' then return new; end if;
    v_type := 'refund_requested';
    v_actor := new.passenger_id;
    v_target := new.booking_id;
    v_role := case when v_actor is null then 'unknown' else 'passenger' end;
    if v_actor is not null then
      select count(*) into v_recent from private.timovo_security_events
      where actor_id=v_actor and event_type=v_type and created_at >= now()-interval '24 hours';
      if v_recent >= 2 then v_severity := 'review'; end if;
    end if;
  elsif tg_table_name = 'vehicles' then
    if tg_op <> 'UPDATE' or new.verification_status is not distinct from old.verification_status then
      return new;
    end if;
    v_type := 'vehicle_review_decided';
    v_actor := coalesce(new.reviewed_by,auth.uid());
    v_target := new.id;
    v_role := case when v_actor is null then 'system' else 'admin' end;
  else
    return new;
  end if;

  insert into private.timovo_security_events(event_type,actor_id,actor_role,target_id,severity)
  values(v_type,v_actor,v_role,v_target,v_severity);
  return new;
end;
$function$;

drop trigger if exists timovo_security_booking_cancelled on public.bookings;
create trigger timovo_security_booking_cancelled
after update of status on public.bookings
for each row execute function private.capture_timovo_security_event();

drop trigger if exists timovo_security_driver_offer_created on public.driver_offers;
create trigger timovo_security_driver_offer_created
after insert on public.driver_offers
for each row execute function private.capture_timovo_security_event();

drop trigger if exists timovo_security_refund_requested on public.trip_refund_requests;
create trigger timovo_security_refund_requested
after insert on public.trip_refund_requests
for each row execute function private.capture_timovo_security_event();

drop trigger if exists timovo_security_vehicle_review_decided on public.vehicles;
create trigger timovo_security_vehicle_review_decided
after update of verification_status on public.vehicles
for each row execute function private.capture_timovo_security_event();

revoke all on function private.capture_timovo_security_event() from public,anon,authenticated;

create or replace function public.admin_list_application_security_events(p_limit integer default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path=''
as $function$
declare v_user uuid := auth.uid();
begin
  perform public.assert_admin_mfa();
  if v_user is null or not exists(select 1 from public.admin_users a where a.user_id=v_user) then
    raise exception 'Administrator access required.' using errcode='42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'event_time',e.created_at,
      'event_type',e.event_type,
      'actor_role',e.actor_role,
      'severity',e.severity
    ) order by e.created_at desc)
    from (
      select created_at,event_type,actor_role,severity
      from private.timovo_security_events
      where created_at >= now()-interval '30 days'
      order by created_at desc
      limit greatest(1,least(coalesce(p_limit,50),100))
    ) e
  ),'[]'::jsonb);
end;
$function$;

revoke all on function public.admin_list_application_security_events(integer) from public,anon;
grant execute on function public.admin_list_application_security_events(integer) to authenticated;
