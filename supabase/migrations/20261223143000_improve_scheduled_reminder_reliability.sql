BEGIN;

CREATE OR REPLACE FUNCTION private.notify_scheduled_booking_participants()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_inserted integer := 0;
BEGIN
  IF NOT pg_catalog.pg_try_advisory_xact_lock(
    pg_catalog.hashtextextended('timovo-scheduled-booking-participant-reminders', 0)
  ) THEN
    RETURN 0;
  END IF;

  -- Wider catch windows protect against scheduler jitter; notification types
  -- remain idempotent, so a booking receives each reminder only once.
  WITH reminder_windows AS (
    SELECT *
    FROM (VALUES
      ('24h'::text, interval '24 hours 5 minutes', interval '23 hours 50 minutes',
       'Scheduled trip tomorrow'::text,
       'Your scheduled TIMOVO trip is coming up in about 24 hours. Open TIMOVO to review your booking details.'::text),
      ('1h'::text, interval '1 hour 5 minutes', interval '55 minutes',
       'Scheduled trip in about an hour'::text,
       'Your scheduled TIMOVO trip is coming up in about an hour. Please review your pickup details and be ready.'::text),
      ('15m'::text, interval '20 minutes', interval '10 minutes',
       'Scheduled trip coming up soon'::text,
       'Your scheduled TIMOVO trip is coming up in about 15 minutes. Please be ready at the agreed pickup point.'::text)
    ) AS w(reminder_key, upper_bound, lower_bound, title, body)
  ),
  due AS (
    SELECT b.id AS booking_id, b.customer_id, b.driver_id,
           w.reminder_key, w.title, w.body
    FROM public.bookings b
    JOIN reminder_windows w
      ON b.scheduled_at > pg_catalog.now() + w.lower_bound
     AND b.scheduled_at <= pg_catalog.now() + w.upper_bound
    WHERE b.driver_id IS NOT NULL
      AND b.status IN ('accepted','arrived')
      AND b.scheduled_at IS NOT NULL
  ),
  recipients AS (
    SELECT d.booking_id, d.customer_id AS user_id,
      'scheduled_passenger_reminder_' || d.reminder_key AS notification_type,
      d.title, d.body
    FROM due d
    UNION ALL
    SELECT d.booking_id, d.driver_id AS user_id,
      'scheduled_driver_reminder_' || d.reminder_key AS notification_type,
      d.title, d.body
    FROM due d
    WHERE d.driver_id IS NOT NULL
  ),
  inserted AS (
    INSERT INTO public.notifications(user_id, booking_id, notification_type, title, body)
    SELECT r.user_id, r.booking_id, r.notification_type, r.title, r.body
    FROM recipients r
    WHERE r.user_id IS NOT NULL
      AND NOT EXISTS (
        SELECT 1
        FROM public.notifications n
        WHERE n.user_id = r.user_id
          AND n.booking_id = r.booking_id
          AND n.notification_type = r.notification_type
      )
    ON CONFLICT DO NOTHING
    RETURNING 1
  )
  SELECT count(*)::integer INTO v_inserted FROM inserted;

  RETURN v_inserted;
END;
$function$;

DO $schedule$
DECLARE
  v_job_id bigint;
BEGIN
  SELECT jobid INTO v_job_id
  FROM cron.job
  WHERE jobname='timovo-scheduled-trip-participant-reminders'
  ORDER BY jobid
  LIMIT 1;

  IF v_job_id IS NOT NULL THEN
    PERFORM cron.alter_job(
      v_job_id,
      schedule := '* * * * *',
      command := 'select private.notify_scheduled_booking_participants();'
    );
  ELSE
    PERFORM cron.schedule(
      'timovo-scheduled-trip-participant-reminders',
      '* * * * *',
      'select private.notify_scheduled_booking_participants();'
    );
  END IF;
END
$schedule$;

COMMIT;