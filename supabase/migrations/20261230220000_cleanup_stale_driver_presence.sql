-- Remove obsolete general driver-presence rows after they are no longer
-- eligible for discovery. Dispatch and FairFare already reject rows older
-- than 90 seconds; this job provides bounded retention for the stale records.
create or replace function private.cleanup_stale_driver_presence()
returns bigint
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_deleted bigint;
begin
  delete from public.driver_presence
  where updated_at < pg_catalog.clock_timestamp() - interval '10 minutes';

  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$function$;

revoke all on function private.cleanup_stale_driver_presence() from public;
revoke all on function private.cleanup_stale_driver_presence() from anon;
revoke all on function private.cleanup_stale_driver_presence() from authenticated;

do $schedule$
declare
  v_job_id bigint;
begin
  select jobid into v_job_id
  from cron.job
  where jobname = 'timovo-clean-stale-driver-presence'
  limit 1;

  if v_job_id is not null then
    perform cron.unschedule(v_job_id);
  end if;

  perform cron.schedule(
    'timovo-clean-stale-driver-presence',
    '*/5 * * * *',
    'select private.cleanup_stale_driver_presence();'
  );
end;
$schedule$;
