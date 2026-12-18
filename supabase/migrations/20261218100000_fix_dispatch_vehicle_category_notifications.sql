-- Normalize the passenger-facing vehicle labels before notifying eligible drivers.
-- The booking form stores labels such as "Motorcycle" and "Economy car",
-- while approved vehicle records use canonical lower-case categories.
-- Without this mapping the existing dispatch trigger silently skips requests.
BEGIN;

CREATE OR REPLACE FUNCTION public.notify_dispatch_ready_drivers_of_new_booking()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_vehicle_category text;
BEGIN
  v_vehicle_category := CASE pg_catalog.lower(pg_catalog.btrim(coalesce(new.vehicle_type,'')))
    WHEN 'motorcycle' THEN 'motorcycle'
    WHEN 'economy car' THEN 'car'
    WHEN 'comfort car' THEN 'car'
    WHEN 'executive car' THEN 'car'
    WHEN 'car' THEN 'car'
    WHEN 'van' THEN 'van'
    WHEN 'truck' THEN 'truck'
    ELSE NULL
  END;

  IF new.status IS DISTINCT FROM 'pending'
     OR new.customer_id IS NULL
     OR new.state IS NULL
     OR new.city IS NULL
     OR v_vehicle_category IS NULL THEN
    RETURN new;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.service_cities sc
    WHERE sc.country = 'Nigeria'
      AND sc.is_active = true
      AND pg_catalog.lower(sc.state) = pg_catalog.lower(new.state)
      AND pg_catalog.lower(sc.city) = pg_catalog.lower(new.city)
  ) THEN
    RETURN new;
  END IF;

  -- Immediate requests notify now; scheduled requests notify only in their
  -- existing 30-minute dispatch window (the scheduled reminder job handles
  -- requests earlier than that).
  IF new.scheduled_at IS NOT NULL
     AND (new.scheduled_at < pg_catalog.now()
       OR new.scheduled_at > pg_catalog.now() + interval '30 minutes') THEN
    RETURN new;
  END IF;

  BEGIN
    INSERT INTO public.notifications(user_id, booking_id, notification_type, title, body)
    SELECT DISTINCT d.id, new.id, 'driver_new_booking_request',
      'New trip request in your area',
      'A passenger has requested a ' || v_vehicle_category ||
      ' in ' || new.city || ', ' || new.state ||
      '. Open Available booking requests to review the journey and send a fare offer.'
    FROM public.drivers d
    JOIN public.driver_presence dp
      ON dp.driver_id = d.id
     AND dp.updated_at >= pg_catalog.now() - interval '90 seconds'
     AND dp.latitude BETWEEN -90 AND 90
     AND dp.longitude BETWEEN -180 AND 180
    WHERE d.verification_status = 'approved'
      AND d.is_available IS TRUE
      AND public.driver_has_current_license(d.id)
      AND pg_catalog.lower(d.operating_state) = pg_catalog.lower(new.state)
      AND pg_catalog.lower(d.operating_city) = pg_catalog.lower(new.city)
      AND EXISTS (
        SELECT 1
        FROM public.vehicles v
        WHERE v.driver_id = d.id
          AND v.vehicle_type = v_vehicle_category
          AND v.verification_status = 'approved'
          AND public.vehicle_has_current_documents(v.id)
      )
      AND NOT EXISTS (
        SELECT 1
        FROM public.bookings active_trip
        WHERE active_trip.driver_id = d.id
          AND active_trip.status IN ('accepted','arrived','in_progress')
      )
      AND d.id <> new.customer_id;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'TIMOVO driver booking notifications could not be saved for booking %', new.id;
  END;

  RETURN new;
END;
$function$;

COMMENT ON FUNCTION public.notify_dispatch_ready_drivers_of_new_booking() IS
  'Notifies eligible, online drivers for new pending bookings; normalizes passenger vehicle labels to canonical driver vehicle categories.';

COMMIT;
