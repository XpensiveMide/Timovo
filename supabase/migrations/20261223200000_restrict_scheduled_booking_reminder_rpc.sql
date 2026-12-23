-- This function is a scheduled, global notification worker. It must not be
-- callable by browser sessions: its SECURITY DEFINER body writes notifications
-- for every due scheduled booking. The pg_cron job runs as postgres.
REVOKE ALL ON FUNCTION private.notify_scheduled_booking_participants()
  FROM PUBLIC, anon, authenticated;

DO $check$
BEGIN
  IF has_function_privilege('anon',
      'private.notify_scheduled_booking_participants()','EXECUTE')
    OR has_function_privilege('authenticated',
      'private.notify_scheduled_booking_participants()','EXECUTE') THEN
    RAISE EXCEPTION 'Scheduled reminder worker must not be executable by client roles';
  END IF;
END
$check$;
