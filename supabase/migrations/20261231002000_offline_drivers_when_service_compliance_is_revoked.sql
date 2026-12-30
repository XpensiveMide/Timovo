-- A driver may already be online when a city or service approval is revoked.
-- Remove online presence immediately if they no longer have any approved vehicle
-- in that city with a currently cleared service mode. The existing driver update
-- trigger then clears stale presence and withdraws pending offers.
create or replace function private.timovo_offline_drivers_without_compliant_service(
  p_city text,
  p_state text
) returns integer
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_count integer := 0;
begin
  if p_city is null or p_state is null then
    return 0;
  end if;

  update public.drivers d
  set is_available=false
  where d.is_available is true
    and lower(btrim(d.operating_city))=lower(btrim(p_city))
    and lower(btrim(d.operating_state))=lower(btrim(p_state))
    -- Preserve live location and availability state during an already-assigned trip.
    and not exists (
      select 1 from public.bookings active_trip
      where active_trip.driver_id=d.id
        and active_trip.status in ('accepted','arrived','in_progress')
    )
    and not exists (
      select 1
      from public.vehicles v
      where v.driver_id=d.id
        and public.driver_has_current_license(d.id)
        and v.verification_status='approved'
        and public.vehicle_has_current_documents(v.id)
        and (
          (lower(btrim(v.vehicle_type))='car'
            and private.timovo_service_area_dispatch_approved(p_city,p_state,'car_ride'))
          or
          (lower(btrim(v.vehicle_type))='motorcycle'
            and private.timovo_service_area_dispatch_approved(p_city,p_state,'motorcycle_parcel'))
        )
    );

  get diagnostics v_count = row_count;
  return v_count;
end;
$function$;

revoke all on function private.timovo_offline_drivers_without_compliant_service(text,text)
  from public,anon,authenticated;

create or replace function private.timovo_reconcile_service_compliance_driver_presence()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_city text;
  v_state text;
begin
  select c.city,c.state into v_city,v_state
  from public.service_cities c
  where c.id = case when tg_op='DELETE' then old.service_city_id else new.service_city_id end;

  if found then
    perform private.timovo_offline_drivers_without_compliant_service(v_city,v_state);
  end if;

  -- If an evidence row is reassigned to another city, reconcile the old city too.
  if tg_op='UPDATE' and old.service_city_id is distinct from new.service_city_id then
    select c.city,c.state into v_city,v_state
    from public.service_cities c
    where c.id=old.service_city_id;
    if found then
      perform private.timovo_offline_drivers_without_compliant_service(v_city,v_state);
    end if;
  end if;

  if tg_op='DELETE' then return old; end if;
  return new;
end;
$function$;

revoke all on function private.timovo_reconcile_service_compliance_driver_presence()
  from public,anon,authenticated;

drop trigger if exists timovo_reconcile_driver_presence_after_compliance_change
  on public.service_area_compliance;
create trigger timovo_reconcile_driver_presence_after_compliance_change
after insert or update or delete on public.service_area_compliance
for each row
execute function private.timovo_reconcile_service_compliance_driver_presence();

create or replace function private.timovo_reconcile_driver_presence_after_city_change()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if tg_op='DELETE' then
    perform private.timovo_offline_drivers_without_compliant_service(old.city,old.state);
    return old;
  end if;

  if new.is_active is distinct from old.is_active
     or new.city is distinct from old.city
     or new.state is distinct from old.state
     or new.country is distinct from old.country then
    perform private.timovo_offline_drivers_without_compliant_service(old.city,old.state);
    perform private.timovo_offline_drivers_without_compliant_service(new.city,new.state);
  end if;
  return new;
end;
$function$;

revoke all on function private.timovo_reconcile_driver_presence_after_city_change()
  from public,anon,authenticated;

drop trigger if exists timovo_reconcile_driver_presence_after_city_change
  on public.service_cities;
create trigger timovo_reconcile_driver_presence_after_city_change
after update of is_active,city,state,country or delete on public.service_cities
for each row
execute function private.timovo_reconcile_driver_presence_after_city_change();


create or replace function private.timovo_reconcile_driver_presence_after_driver_change()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if new.operating_city is distinct from old.operating_city
     or new.operating_state is distinct from old.operating_state then
    perform private.timovo_offline_drivers_without_compliant_service(
      new.operating_city,new.operating_state
    );
  end if;
  return new;
end;
$function$;

revoke all on function private.timovo_reconcile_driver_presence_after_driver_change()
  from public,anon,authenticated;

drop trigger if exists timovo_reconcile_driver_presence_after_driver_change
  on public.drivers;
create trigger timovo_reconcile_driver_presence_after_driver_change
after update of operating_city,operating_state on public.drivers
for each row
execute function private.timovo_reconcile_driver_presence_after_driver_change();


-- If compliance is revoked during an active trip, preserve that trip. Recheck
-- immediately when the trip ends so the driver cannot remain online afterward.
create or replace function private.timovo_reconcile_driver_after_trip_status_change()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_city text;
  v_state text;
begin
  if old.status in ('accepted','arrived','in_progress')
     and new.status not in ('accepted','arrived','in_progress')
     and new.driver_id is not null then
    select d.operating_city,d.operating_state
      into v_city,v_state
    from public.drivers d
    where d.id=new.driver_id;

    if found then
      perform private.timovo_offline_drivers_without_compliant_service(v_city,v_state);
    end if;
  end if;
  return new;
end;
$function$;

revoke all on function private.timovo_reconcile_driver_after_trip_status_change()
  from public,anon,authenticated;

drop trigger if exists timovo_reconcile_driver_after_trip_status_change
  on public.bookings;
create trigger timovo_reconcile_driver_after_trip_status_change
after update of status on public.bookings
for each row
when (old.status is distinct from new.status)
execute function private.timovo_reconcile_driver_after_trip_status_change();
