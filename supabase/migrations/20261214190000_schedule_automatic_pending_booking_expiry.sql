-- Run pending-booking expiry once per minute.
-- Recreate the named job so repeated deployments never create duplicates.

do $block$
declare
  v_job_id bigint;
begin
  for v_job_id in
    select jobid
    from cron.job
    where jobname = 'timovo-expire-unassigned-pending-bookings'
  loop
    perform cron.unschedule(v_job_id);
  end loop;

  perform cron.schedule(
    'timovo-expire-unassigned-pending-bookings',
    '* * * * *',
    'select private.expire_unassigned_pending_bookings();'
  );
end;
$block$;
