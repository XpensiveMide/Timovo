create or replace function private.disable_ineligible_online_drivers()
returns integer
language plpgsql
security definer
set search_path = pg_catalog, public, private
as $function$
declare
  v_disabled integer := 0;
begin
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
     );

  get diagnostics v_disabled = row_count;
  return v_disabled;
end;
$function$;

revoke all on function private.disable_ineligible_online_drivers() from public, anon, authenticated;

do $schedule$
declare
  v_job_id bigint;
begin
  select jobid into v_job_id
    from cron.job
   where jobname = 'timovo-disable-drivers-with-expired-documents'
   limit 1;

  if v_job_id is not null then
    perform cron.unschedule(v_job_id);
  end if;

  perform cron.schedule(
    'timovo-disable-drivers-with-expired-documents',
    '*/5 * * * *',
    'select private.disable_ineligible_online_drivers();'
  );
end;
$schedule$;