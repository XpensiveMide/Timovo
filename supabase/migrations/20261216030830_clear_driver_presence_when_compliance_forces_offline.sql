CREATE OR REPLACE FUNCTION private.disable_ineligible_online_drivers()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public', 'private'
AS $function$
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
       and (
         not public.driver_has_current_license(d.id)
         or not exists (
           select 1
             from public.vehicles v
             join public.service_cities sc
               on lower(sc.state) = lower(d.operating_state)
              and lower(sc.city) = lower(d.operating_city)
              and sc.country = 'Nigeria'
              and sc.is_active = true
            where v.driver_id = d.id
              and v.verification_status = 'approved'
              and public.vehicle_has_current_documents(v.id)
         )
       )
    returning d.id
  )
  select coalesce(array_agg(id), array[]::uuid[])
    into v_disabled_ids
    from disabled;

  v_disabled := coalesce(cardinality(v_disabled_ids), 0);

  if v_disabled > 0 then
    -- Remove stale location records immediately when a driver is forced offline.
    delete from public.driver_presence
     where driver_id = any(v_disabled_ids);

    insert into public.notifications(user_id, notification_type, title, body)
    select id,
           'driver_documents_expired',
           'You have been taken offline',
           'A required driver licence or vehicle document is expired, missing or awaiting approval, or your service area is inactive. Upload current documents and wait for approval before going online again. Any active trip was left uninterrupted.'
      from unnest(v_disabled_ids) as id;
  end if;

  return v_disabled;
end;
$function$;