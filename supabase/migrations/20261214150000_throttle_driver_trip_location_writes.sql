CREATE TABLE IF NOT EXISTS private.timovo_driver_location_write_guard (
  booking_id uuid NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
  driver_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  last_write_at timestamptz NOT NULL,
  PRIMARY KEY (booking_id, driver_id)
);

ALTER TABLE private.timovo_driver_location_write_guard ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.timovo_driver_location_write_guard FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.validate_driver_location_write()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  v_approved boolean;
  v_trip_ok boolean;
  v_write_allowed boolean;
BEGIN
  IF auth.uid() IS NULL OR auth.uid() <> NEW.driver_id THEN
    RAISE EXCEPTION 'You can only publish your own location.' USING ERRCODE = '42501';
  END IF;

  SELECT (d.verification_status = 'approved') INTO v_approved
  FROM public.drivers d WHERE d.id = NEW.driver_id;

  IF coalesce(v_approved, false) IS NOT TRUE THEN
    RAISE EXCEPTION 'Only approved drivers can share live location.' USING ERRCODE = '42501';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id = NEW.booking_id
      AND b.driver_id = NEW.driver_id
      AND b.status IN ('accepted','arrived','in_progress')
  ) INTO v_trip_ok;

  IF NOT coalesce(v_trip_ok, false) THEN
    RAISE EXCEPTION 'Location can only be shared for your active assigned trip.' USING ERRCODE = '42501';
  END IF;

  INSERT INTO private.timovo_driver_location_write_guard AS guard
    (booking_id, driver_id, last_write_at)
  VALUES
    (NEW.booking_id, NEW.driver_id, pg_catalog.clock_timestamp())
  ON CONFLICT (booking_id, driver_id)
  DO UPDATE SET last_write_at = EXCLUDED.last_write_at
  WHERE guard.last_write_at <= pg_catalog.clock_timestamp() - interval '3 seconds'
  RETURNING true INTO v_write_allowed;

  IF NOT coalesce(v_write_allowed, false) THEN
    RAISE EXCEPTION 'Location updates are arriving too quickly. Please wait a moment and try again.'
      USING ERRCODE = 'P0001';
  END IF;

  NEW.updated_at := pg_catalog.now();
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.validate_driver_location_write() FROM PUBLIC, anon, authenticated;
