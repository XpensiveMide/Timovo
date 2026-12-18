-- Correct cancellation attribution in passenger, assigned-driver and dispatch notifications.

-- Fail closed if the existing booking triggers are missing or wired to the wrong functions.
-- Replacing trigger functions alone would otherwise appear successful while sending no notices.
DO $migration$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_trigger t
    JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
    JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
    JOIN pg_catalog.pg_proc p ON p.oid = t.tgfoid
    JOIN pg_catalog.pg_namespace pn ON pn.oid = p.pronamespace
    WHERE NOT t.tgisinternal
      AND t.tgenabled <> 'D'
      AND pn.nspname = 'public'
      AND n.nspname = 'public'
      AND c.relname = 'bookings'
      AND t.tgname = 'trg_notify_booking_status_change'
      AND p.proname = 'notify_booking_status_change'
  ) THEN
    RAISE EXCEPTION 'TIMOVO cancellation migration requires trg_notify_booking_status_change on public.bookings';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_trigger t
    JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
    JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
    JOIN pg_catalog.pg_proc p ON p.oid = t.tgfoid
    JOIN pg_catalog.pg_namespace pn ON pn.oid = p.pronamespace
    WHERE NOT t.tgisinternal
      AND t.tgenabled <> 'D'
      AND pn.nspname = 'public'
      AND n.nspname = 'public'
      AND c.relname = 'bookings'
      AND t.tgname = 'trg_notify_drivers_when_booking_becomes_unavailable'
      AND p.proname = 'notify_drivers_when_booking_becomes_unavailable'
  ) THEN
    RAISE EXCEPTION 'TIMOVO cancellation migration requires trg_notify_drivers_when_booking_becomes_unavailable on public.bookings';
  END IF;
END;
$migration$;

-- The booking cancellation RPCs record cancelled_by; use that server-owned actor
-- instead of assuming every cancelled request was cancelled by its passenger.

CREATE OR REPLACE FUNCTION public.notify_booking_status_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_title text;
  v_body text;
  v_reason text;
  v_customer_actor text;
  v_driver_actor text;
BEGIN
  IF new.status IS NOT DISTINCT FROM old.status THEN
    RETURN new;
  END IF;

  IF new.status = 'accepted' THEN
    v_title := 'Driver assigned';
    v_body := 'A driver has been assigned to your TIMOVO booking.';
  ELSIF new.status = 'arrived' THEN
    v_title := 'Driver arrived';
    v_body := 'Your driver has marked arrival at the pickup point.';
  ELSIF new.status = 'in_progress' THEN
    v_title := 'Trip started';
    v_body := 'Your TIMOVO journey is now in progress.';
  ELSIF new.status = 'completed' THEN
    v_title := 'Trip completed';
    v_body := 'Your TIMOVO journey has been marked as completed.';
  ELSIF new.status = 'cancelled' THEN
    v_reason := coalesce(nullif(pg_catalog.btrim(new.cancellation_reason), ''), 'No reason was recorded.');

    v_customer_actor := CASE
      WHEN new.cancelled_by = new.customer_id THEN 'you'
      WHEN new.driver_id IS NOT NULL AND new.cancelled_by = new.driver_id THEN 'your assigned driver'
      WHEN new.cancelled_by IS NOT NULL THEN 'TIMOVO support'
      ELSE 'an unrecorded source'
    END;

    v_driver_actor := CASE
      WHEN new.cancelled_by = new.customer_id THEN 'the passenger'
      WHEN new.driver_id IS NOT NULL AND new.cancelled_by = new.driver_id THEN 'you'
      WHEN new.cancelled_by IS NOT NULL THEN 'TIMOVO support'
      ELSE 'an unrecorded source'
    END;

    v_title := 'Booking cancelled';
    v_body := 'Your booking was cancelled by ' || v_customer_actor || '. Reason: ' || v_reason;
  ELSE
    RETURN new;
  END IF;

  INSERT INTO public.notifications(user_id, booking_id, notification_type, title, body)
  VALUES(new.customer_id, new.id, 'booking_' || new.status, v_title, v_body);

  IF new.driver_id IS NOT NULL THEN
    INSERT INTO public.notifications(user_id, booking_id, notification_type, title, body)
    VALUES(
      new.driver_id,
      new.id,
      'trip_' || new.status,
      CASE WHEN new.status = 'cancelled' THEN 'Booking cancelled' ELSE 'Trip status updated' END,
      CASE
        WHEN new.status = 'cancelled'
          THEN 'This trip was cancelled by ' || v_driver_actor || '. Reason: ' || v_reason
        ELSE 'The trip status is now ' || replace(new.status, '_', ' ') || '.'
      END
    );
  END IF;

  RETURN new;
END;
$function$;

CREATE OR REPLACE FUNCTION public.notify_drivers_when_booking_becomes_unavailable()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_reason text;
  v_actor text;
BEGIN
  IF new.status IS NOT DISTINCT FROM old.status OR new.status <> 'cancelled' THEN
    RETURN new;
  END IF;

  v_reason := coalesce(nullif(pg_catalog.btrim(new.cancellation_reason), ''), 'No reason was recorded.');
  v_actor := CASE
    WHEN new.cancelled_by = new.customer_id THEN 'the passenger'
    WHEN new.driver_id IS NOT NULL AND new.cancelled_by = new.driver_id THEN 'the assigned driver'
    WHEN new.cancelled_by IS NOT NULL THEN 'TIMOVO support'
    ELSE 'an unrecorded source'
  END;

  BEGIN
    INSERT INTO public.notifications(user_id, booking_id, notification_type, title, body)
    SELECT DISTINCT recipients.user_id, new.id, 'driver_booking_cancelled',
      'Request no longer available',
      'This request is no longer available. Cancelled by ' || v_actor || '. Reason: ' || v_reason
    FROM (
      SELECT n.user_id
      FROM public.notifications n
      WHERE n.booking_id = new.id
        AND n.notification_type IN ('driver_new_booking_request', 'driver_scheduled_booking_request', 'passenger_counteroffer')
      UNION
      SELECT o.driver_id AS user_id
      FROM public.driver_offers o
      WHERE o.booking_id = new.id
    ) recipients
    WHERE recipients.user_id IS NOT NULL
      AND recipients.user_id IS DISTINCT FROM new.driver_id
      AND NOT EXISTS (
        SELECT 1
        FROM public.notifications already_sent
        WHERE already_sent.user_id = recipients.user_id
          AND already_sent.booking_id = new.id
          AND already_sent.notification_type = 'driver_booking_cancelled'
      );
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'TIMOVO driver cancellation notifications could not be saved for booking %', new.id;
  END;

  RETURN new;
END;
$function$;

COMMENT ON FUNCTION public.notify_booking_status_change() IS
  'Notifies passengers and assigned drivers of booking lifecycle changes, identifying the recorded cancellation actor and reason.';
COMMENT ON FUNCTION public.notify_drivers_when_booking_becomes_unavailable() IS
  'Notifies previously offered drivers when a booking is cancelled, with accurate actor attribution and cancellation reason.';
