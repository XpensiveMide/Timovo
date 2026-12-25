-- Keep driver availability aligned with independently verified city/service approval.
-- Dispatch already checks the selected service mode; this additionally prevents
-- drivers appearing online in an area where none of their verified vehicle modes
-- is approved, and takes them offline after compliance is withdrawn.

create or replace function private.timovo_guard_driver_online_service_area()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.is_available is true
     and old.is_available is distinct from true
     and not exists (
       select 1
       from public.service_cities sc
       join public.vehicles v on v.driver_id = new.id
       where sc.country = 'Nigeria'
         and sc.is_active is true
         and pg_catalog.lower(pg_catalog.btrim(sc.state)) =
             pg_catalog.lower(pg_catalog.btrim(new.operating_state))
         and pg_catalog.lower(pg_catalog.btrim(sc.city)) =
             pg_catalog.lower(pg_catalog.btrim(new.operating_city))
         and v.verification_status = 'approved'
         and public.vehicle_has_current_documents(v.id)
         and (
           (v.vehicle_type = 'car'
             and coalesce(
               (private.timovo_service_area_compliance_snapshot(sc.id,'car_ride')->>'ready')::boolean,
               false
             ))
           or
           (v.vehicle_type = 'motorcycle'
             and coalesce(
               (private.timovo_service_area_compliance_snapshot(sc.id,'motorcycle_parcel')->>'ready')::boolean,
               false
             ))
         )
     ) then
    raise exception 'You cannot go online until at least one of your approved vehicle services has independent city and service-area approval.';
  end if;
  return new;
end;
$$;

revoke all on function private.timovo_guard_driver_online_service_area()
  from public, anon, authenticated;

drop trigger if exists timovo_guard_driver_online_service_area on public.drivers;
create trigger timovo_guard_driver_online_service_area
before update of is_available on public.drivers
for each row
when (new.is_available is true and old.is_available is distinct from true)
execute function private.timovo_guard_driver_online_service_area();

-- Compliance can be withdrawn while a driver is already online. Dispatch remains
-- blocked immediately; this job also removes stale online presence promptly.
create or replace function private.disable_online_drivers_without_verified_service_area()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_disabled_ids uuid[];
  v_disabled integer := 0;
begin
  with disabled as (
    update public.drivers d
       set is_available = false
     where d.is_available is true
       and not exists (
         select 1
         from public.bookings b
         where b.driver_id = d.id
           and b.status in ('accepted','arrived','in_progress')
       )
       and not exists (
         select 1
         from public.service_cities sc
         join public.vehicles v on v.driver_id = d.id
         where sc.country = 'Nigeria'
           and sc.is_active is true
           and pg_catalog.lower(pg_catalog.btrim(sc.state)) =
               pg_catalog.lower(pg_catalog.btrim(d.operating_state))
           and pg_catalog.lower(pg_catalog.btrim(sc.city)) =
               pg_catalog.lower(pg_catalog.btrim(d.operating_city))
           and v.verification_status = 'approved'
           and public.vehicle_has_current_documents(v.id)
           and (
             (v.vehicle_type = 'car'
               and coalesce(
                 (private.timovo_service_area_compliance_snapshot(sc.id,'car_ride')->>'ready')::boolean,
                 false
               ))
             or
             (v.vehicle_type = 'motorcycle'
               and coalesce(
                 (private.timovo_service_area_compliance_snapshot(sc.id,'motorcycle_parcel')->>'ready')::boolean,
                 false
               ))
           )
       )
    returning d.id
  )
  select coalesce(pg_catalog.array_agg(id), array[]::uuid[])
    into v_disabled_ids
    from disabled;

  v_disabled := coalesce(pg_catalog.cardinality(v_disabled_ids), 0);

  if v_disabled > 0 then
    delete from public.driver_presence
     where driver_id = any(v_disabled_ids);

    insert into public.notifications(user_id, notification_type, title, body)
    select disabled.driver_id,
           'driver_service_area_not_approved',
           'You have been taken offline',
           'Your approved vehicle service no longer has current independent city and service-area approval. New requests are paused until the required approval is restored. Any active trip was left uninterrupted.'
      from unnest(v_disabled_ids) as disabled(driver_id);
  end if;

  return v_disabled;
end;
$$;

revoke all on function private.disable_online_drivers_without_verified_service_area()
  from public, anon, authenticated;

do $schedule$
declare
  v_job_id bigint;
begin
  -- Supabase production has pg_cron enabled. Some disposable local stacks
  -- omit the extension, so keep the trigger/function migration replayable there.
  if pg_catalog.to_regclass('cron.job') is not null then
    select jobid into v_job_id
      from cron.job
     where jobname = 'timovo-disable-drivers-without-verified-service-area'
     limit 1;

    if v_job_id is not null then
      perform cron.unschedule(v_job_id);
    end if;

    perform cron.schedule(
      'timovo-disable-drivers-without-verified-service-area',
      '* * * * *',
      'select private.disable_online_drivers_without_verified_service_area();'
    );
  end if;
end;
$schedule$;
