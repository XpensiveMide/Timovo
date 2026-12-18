-- Additive parcel-delivery foundation. Existing ride bookings and user data remain unchanged.
ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS recipient_name text,
  ADD COLUMN IF NOT EXISTS recipient_phone text,
  ADD COLUMN IF NOT EXISTS package_description text,
  ADD COLUMN IF NOT EXISTS package_category text,
  ADD COLUMN IF NOT EXISTS package_weight_kg numeric(8,2),
  ADD COLUMN IF NOT EXISTS delivery_instructions text,
  ADD COLUMN IF NOT EXISTS delivery_status text NOT NULL DEFAULT 'not_applicable';

DO $migration$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid = 'public.bookings'::regclass
      AND conname = 'bookings_delivery_status_check'
  ) THEN
    ALTER TABLE public.bookings
      ADD CONSTRAINT bookings_delivery_status_check
      CHECK (delivery_status IN (
        'not_applicable','awaiting_pickup','picked_up','in_transit',
        'delivery_attempted','delivered','failed_delivery'
      ));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid = 'public.bookings'::regclass
      AND conname = 'bookings_package_weight_check'
  ) THEN
    ALTER TABLE public.bookings
      ADD CONSTRAINT bookings_package_weight_check
      CHECK (package_weight_kg IS NULL OR package_weight_kg BETWEEN 0.1 AND 1000);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid = 'public.bookings'::regclass
      AND conname = 'bookings_package_category_check'
  ) THEN
    ALTER TABLE public.bookings
      ADD CONSTRAINT bookings_package_category_check
      CHECK (package_category IS NULL OR package_category IN (
        'document','parcel','food','fragile','commercial_goods','other'
      ));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid = 'public.bookings'::regclass
      AND conname = 'bookings_delivery_details_length_check'
  ) THEN
    ALTER TABLE public.bookings
      ADD CONSTRAINT bookings_delivery_details_length_check
      CHECK (
        (recipient_name IS NULL OR char_length(btrim(recipient_name)) BETWEEN 2 AND 120)
        AND (recipient_phone IS NULL OR char_length(btrim(recipient_phone)) BETWEEN 7 AND 24)
        AND (package_description IS NULL OR char_length(btrim(package_description)) BETWEEN 3 AND 500)
        AND (delivery_instructions IS NULL OR char_length(delivery_instructions) <= 1000)
      );
  END IF;
END;
$migration$;

-- Initialise delivery status only for newly-created delivery bookings.
CREATE OR REPLACE FUNCTION public.timovo_set_initial_delivery_status()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO ''
AS $function$
BEGIN
  IF NEW.service_type IN ('express','logistics') THEN
    IF nullif(pg_catalog.btrim(NEW.recipient_name), '') IS NULL
       OR nullif(pg_catalog.btrim(NEW.recipient_phone), '') IS NULL
       OR NEW.recipient_phone !~ '^(\\+?234|0)[789][0-9]{9}
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_timovo_set_initial_delivery_status ON public.bookings;
CREATE TRIGGER trg_timovo_set_initial_delivery_status
BEFORE INSERT ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.timovo_set_initial_delivery_status();

CREATE TABLE IF NOT EXISTS public.delivery_tracking_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
  actor_id uuid NOT NULL REFERENCES auth.users(id),
  event_type text NOT NULL CHECK (event_type IN (
    'picked_up','in_transit','delivery_attempted','delivered','failed_delivery'
  )),
  note text NOT NULL DEFAULT '',
  proof_object_path text,
  latitude double precision,
  longitude double precision,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT delivery_tracking_note_length CHECK (char_length(note) <= 500),
  CONSTRAINT delivery_tracking_proof_path_check CHECK (proof_object_path IS NULL OR (proof_object_path LIKE booking_id::text || '/%' AND char_length(proof_object_path) <= 500)),
  CONSTRAINT delivery_tracking_latitude_range CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
  CONSTRAINT delivery_tracking_longitude_range CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
  CONSTRAINT delivery_tracking_coordinate_pair CHECK ((latitude IS NULL) = (longitude IS NULL))
);

CREATE INDEX IF NOT EXISTS delivery_tracking_events_booking_created_idx
  ON public.delivery_tracking_events (booking_id, created_at DESC);

-- Private proof-of-delivery images. Only the assigned driver can upload;
-- only the passenger and assigned driver can view.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('delivery-proof', 'delivery-proof', false, 5242880, ARRAY['image/jpeg','image/png','image/webp'])
ON CONFLICT (id) DO UPDATE
SET public = false,
    file_size_limit = 5242880,
    allowed_mime_types = ARRAY['image/jpeg','image/png','image/webp'];

DROP POLICY IF EXISTS "Delivery participants read proof files" ON storage.objects;
CREATE POLICY "Delivery participants read proof files"
ON storage.objects
FOR SELECT
TO authenticated
USING (
  bucket_id = 'delivery-proof'
  AND EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id::text = split_part(storage.objects.name, '/', 1)
      AND (b.customer_id = (SELECT auth.uid()) OR b.driver_id = (SELECT auth.uid()))
      AND b.service_type IN ('express','logistics')
  )
);

DROP POLICY IF EXISTS "Assigned delivery drivers upload proof files" ON storage.objects;
CREATE POLICY "Assigned delivery drivers upload proof files"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'delivery-proof'
  AND storage.objects.name ~ '^[0-9a-fA-F-]{36}/[A-Za-z0-9._-]+

DROP POLICY IF EXISTS "Delivery participants read tracking events" ON public.delivery_tracking_events;
CREATE POLICY "Delivery participants read tracking events"
ON public.delivery_tracking_events
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.id = delivery_tracking_events.booking_id
      AND (b.customer_id = (SELECT auth.uid()) OR b.driver_id = (SELECT auth.uid()))
      AND b.service_type IN ('express','logistics')
  )
);

DROP POLICY IF EXISTS "Assigned delivery drivers record tracking events" ON public.delivery_tracking_events;
CREATE POLICY "Assigned delivery drivers record tracking events"
ON public.delivery_tracking_events
FOR INSERT
TO authenticated
WITH CHECK (
  actor_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.id = delivery_tracking_events.booking_id
      AND b.driver_id = (SELECT auth.uid())
      AND b.service_type IN ('express','logistics')
      AND b.status IN ('accepted','arrived','in_progress')
  )
);

-- Enforce delivery progression and keep the booking's current delivery status
-- transactionally aligned with its append-only tracking history.
CREATE OR REPLACE FUNCTION public.timovo_apply_delivery_tracking_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_current_status text;
  v_booking_service text;
  v_booking_driver uuid;
  v_booking_status text;
  v_next_status text;
BEGIN
  SELECT b.delivery_status, b.service_type, b.driver_id, b.status
    INTO v_current_status, v_booking_service, v_booking_driver, v_booking_status
  FROM public.bookings b
  WHERE b.id = NEW.booking_id
  FOR UPDATE;

  IF NOT FOUND OR v_booking_service NOT IN ('express','logistics') THEN
    RAISE EXCEPTION 'Tracking events are only available for active delivery bookings';
  END IF;

  IF NEW.actor_id IS DISTINCT FROM v_booking_driver
     OR NEW.actor_id IS DISTINCT FROM auth.uid()
     OR v_booking_status NOT IN ('accepted','arrived','in_progress') THEN
    RAISE EXCEPTION 'Only the assigned driver can update an active delivery';
  END IF;

  IF NEW.event_type = 'delivered' AND NEW.proof_object_path IS NULL THEN
    RAISE EXCEPTION 'A proof-of-delivery image is required before marking a parcel delivered';
  END IF;

  IF NEW.proof_object_path IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM storage.objects o
    WHERE o.bucket_id = 'delivery-proof'
      AND o.name = NEW.proof_object_path
  ) THEN
    RAISE EXCEPTION 'The proof-of-delivery file could not be verified';
  END IF;

  IF NEW.event_type = 'picked_up' AND v_current_status = 'awaiting_pickup' THEN
    v_next_status := 'picked_up';
  ELSIF NEW.event_type = 'in_transit' AND v_current_status = 'picked_up' THEN
    v_next_status := 'in_transit';
  ELSIF NEW.event_type = 'delivery_attempted' AND v_current_status IN ('picked_up','in_transit') THEN
    v_next_status := 'delivery_attempted';
  ELSIF NEW.event_type = 'delivered' AND v_current_status IN ('picked_up','in_transit','delivery_attempted') THEN
    v_next_status := 'delivered';
  ELSIF NEW.event_type = 'failed_delivery' AND v_current_status IN ('picked_up','in_transit','delivery_attempted') THEN
    v_next_status := 'failed_delivery';
  ELSE
    RAISE EXCEPTION 'Invalid delivery tracking transition from % using %', v_current_status, NEW.event_type;
  END IF;

  UPDATE public.bookings
  SET delivery_status = v_next_status
  WHERE id = NEW.booking_id;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_timovo_apply_delivery_tracking_event ON public.delivery_tracking_events;
CREATE TRIGGER trg_timovo_apply_delivery_tracking_event
BEFORE INSERT ON public.delivery_tracking_events
FOR EACH ROW
EXECUTE FUNCTION public.timovo_apply_delivery_tracking_event();

REVOKE ALL ON FUNCTION public.timovo_set_initial_delivery_status() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.timovo_apply_delivery_tracking_event() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.delivery_tracking_events FROM PUBLIC, anon, authenticated;\nGRANT SELECT, INSERT ON public.delivery_tracking_events TO authenticated;

  AND EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id::text = split_part(storage.objects.name, '/', 1)
      AND b.driver_id = (SELECT auth.uid())
      AND b.service_type IN ('express','logistics')
      AND b.status IN ('accepted','arrived','in_progress')
  )
);

ALTER TABLE public.delivery_tracking_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Delivery participants read tracking events" ON public.delivery_tracking_events;
CREATE POLICY "Delivery participants read tracking events"
ON public.delivery_tracking_events
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.id = delivery_tracking_events.booking_id
      AND (b.customer_id = (SELECT auth.uid()) OR b.driver_id = (SELECT auth.uid()))
      AND b.service_type IN ('express','logistics')
  )
);

DROP POLICY IF EXISTS "Assigned delivery drivers record tracking events" ON public.delivery_tracking_events;
CREATE POLICY "Assigned delivery drivers record tracking events"
ON public.delivery_tracking_events
FOR INSERT
TO authenticated
WITH CHECK (
  actor_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.id = delivery_tracking_events.booking_id
      AND b.driver_id = (SELECT auth.uid())
      AND b.service_type IN ('express','logistics')
      AND b.status IN ('accepted','arrived','in_progress')
  )
);

-- Enforce delivery progression and keep the booking's current delivery status
-- transactionally aligned with its append-only tracking history.
CREATE OR REPLACE FUNCTION public.timovo_apply_delivery_tracking_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_current_status text;
  v_booking_service text;
  v_booking_driver uuid;
  v_booking_status text;
  v_next_status text;
BEGIN
  SELECT b.delivery_status, b.service_type, b.driver_id, b.status
    INTO v_current_status, v_booking_service, v_booking_driver, v_booking_status
  FROM public.bookings b
  WHERE b.id = NEW.booking_id
  FOR UPDATE;

  IF NOT FOUND OR v_booking_service NOT IN ('express','logistics') THEN
    RAISE EXCEPTION 'Tracking events are only available for active delivery bookings';
  END IF;

  IF NEW.actor_id IS DISTINCT FROM v_booking_driver
     OR NEW.actor_id IS DISTINCT FROM auth.uid()
     OR v_booking_status NOT IN ('accepted','arrived','in_progress') THEN
    RAISE EXCEPTION 'Only the assigned driver can update an active delivery';
  END IF;

  IF NEW.event_type = 'picked_up' AND v_current_status = 'awaiting_pickup' THEN
    v_next_status := 'picked_up';
  ELSIF NEW.event_type = 'in_transit' AND v_current_status = 'picked_up' THEN
    v_next_status := 'in_transit';
  ELSIF NEW.event_type = 'delivery_attempted' AND v_current_status IN ('picked_up','in_transit') THEN
    v_next_status := 'delivery_attempted';
  ELSIF NEW.event_type = 'delivered' AND v_current_status IN ('picked_up','in_transit','delivery_attempted') THEN
    v_next_status := 'delivered';
  ELSIF NEW.event_type = 'failed_delivery' AND v_current_status IN ('picked_up','in_transit','delivery_attempted') THEN
    v_next_status := 'failed_delivery';
  ELSE
    RAISE EXCEPTION 'Invalid delivery tracking transition from % using %', v_current_status, NEW.event_type;
  END IF;

  UPDATE public.bookings
  SET delivery_status = v_next_status
  WHERE id = NEW.booking_id;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_timovo_apply_delivery_tracking_event ON public.delivery_tracking_events;
CREATE TRIGGER trg_timovo_apply_delivery_tracking_event
BEFORE INSERT ON public.delivery_tracking_events
FOR EACH ROW
EXECUTE FUNCTION public.timovo_apply_delivery_tracking_event();

REVOKE ALL ON FUNCTION public.timovo_set_initial_delivery_status() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.timovo_apply_delivery_tracking_event() FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT ON public.delivery_tracking_events TO authenticated;

       OR NEW.package_category NOT IN ('document','parcel','food','fragile','commercial_goods','other')
       OR nullif(pg_catalog.btrim(NEW.package_description), '') IS NULL THEN
      RAISE EXCEPTION 'Express and Logistics bookings require valid recipient and package details';
    END IF;
    IF NEW.delivery_status IS NULL OR NEW.delivery_status = 'not_applicable' THEN
      NEW.delivery_status := 'awaiting_pickup';
    END IF;
  ELSE
    NEW.delivery_status := 'not_applicable';
    NEW.recipient_name := NULL;
    NEW.recipient_phone := NULL;
    NEW.package_description := NULL;
    NEW.package_category := NULL;
    NEW.package_weight_kg := NULL;
    NEW.delivery_instructions := NULL;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_timovo_set_initial_delivery_status ON public.bookings;
CREATE TRIGGER trg_timovo_set_initial_delivery_status
BEFORE INSERT ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.timovo_set_initial_delivery_status();

CREATE TABLE IF NOT EXISTS public.delivery_tracking_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
  actor_id uuid NOT NULL REFERENCES auth.users(id),
  event_type text NOT NULL CHECK (event_type IN (
    'picked_up','in_transit','delivery_attempted','delivered','failed_delivery'
  )),
  note text NOT NULL DEFAULT '',
  proof_object_path text,
  latitude double precision,
  longitude double precision,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT delivery_tracking_note_length CHECK (char_length(note) <= 500),
  CONSTRAINT delivery_tracking_proof_path_check CHECK (proof_object_path IS NULL OR (proof_object_path LIKE booking_id::text || '/%' AND char_length(proof_object_path) <= 500)),
  CONSTRAINT delivery_tracking_latitude_range CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
  CONSTRAINT delivery_tracking_longitude_range CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
  CONSTRAINT delivery_tracking_coordinate_pair CHECK ((latitude IS NULL) = (longitude IS NULL))
);

CREATE INDEX IF NOT EXISTS delivery_tracking_events_booking_created_idx
  ON public.delivery_tracking_events (booking_id, created_at DESC);

-- Private proof-of-delivery images. Only the assigned driver can upload;
-- only the passenger and assigned driver can view.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('delivery-proof', 'delivery-proof', false, 5242880, ARRAY['image/jpeg','image/png','image/webp'])
ON CONFLICT (id) DO UPDATE
SET public = false,
    file_size_limit = 5242880,
    allowed_mime_types = ARRAY['image/jpeg','image/png','image/webp'];

DROP POLICY IF EXISTS "Delivery participants read proof files" ON storage.objects;
CREATE POLICY "Delivery participants read proof files"
ON storage.objects
FOR SELECT
TO authenticated
USING (
  bucket_id = 'delivery-proof'
  AND EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id::text = split_part(storage.objects.name, '/', 1)
      AND (b.customer_id = (SELECT auth.uid()) OR b.driver_id = (SELECT auth.uid()))
      AND b.service_type IN ('express','logistics')
  )
);

DROP POLICY IF EXISTS "Assigned delivery drivers upload proof files" ON storage.objects;
CREATE POLICY "Assigned delivery drivers upload proof files"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'delivery-proof'
  AND storage.objects.name ~ '^[0-9a-fA-F-]{36}/[A-Za-z0-9._-]+

DROP POLICY IF EXISTS "Delivery participants read tracking events" ON public.delivery_tracking_events;
CREATE POLICY "Delivery participants read tracking events"
ON public.delivery_tracking_events
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.id = delivery_tracking_events.booking_id
      AND (b.customer_id = (SELECT auth.uid()) OR b.driver_id = (SELECT auth.uid()))
      AND b.service_type IN ('express','logistics')
  )
);

DROP POLICY IF EXISTS "Assigned delivery drivers record tracking events" ON public.delivery_tracking_events;
CREATE POLICY "Assigned delivery drivers record tracking events"
ON public.delivery_tracking_events
FOR INSERT
TO authenticated
WITH CHECK (
  actor_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.id = delivery_tracking_events.booking_id
      AND b.driver_id = (SELECT auth.uid())
      AND b.service_type IN ('express','logistics')
      AND b.status IN ('accepted','arrived','in_progress')
  )
);

-- Enforce delivery progression and keep the booking's current delivery status
-- transactionally aligned with its append-only tracking history.
CREATE OR REPLACE FUNCTION public.timovo_apply_delivery_tracking_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_current_status text;
  v_booking_service text;
  v_booking_driver uuid;
  v_booking_status text;
  v_next_status text;
BEGIN
  SELECT b.delivery_status, b.service_type, b.driver_id, b.status
    INTO v_current_status, v_booking_service, v_booking_driver, v_booking_status
  FROM public.bookings b
  WHERE b.id = NEW.booking_id
  FOR UPDATE;

  IF NOT FOUND OR v_booking_service NOT IN ('express','logistics') THEN
    RAISE EXCEPTION 'Tracking events are only available for active delivery bookings';
  END IF;

  IF NEW.actor_id IS DISTINCT FROM v_booking_driver
     OR NEW.actor_id IS DISTINCT FROM auth.uid()
     OR v_booking_status NOT IN ('accepted','arrived','in_progress') THEN
    RAISE EXCEPTION 'Only the assigned driver can update an active delivery';
  END IF;

  IF NEW.event_type = 'picked_up' AND v_current_status = 'awaiting_pickup' THEN
    v_next_status := 'picked_up';
  ELSIF NEW.event_type = 'in_transit' AND v_current_status = 'picked_up' THEN
    v_next_status := 'in_transit';
  ELSIF NEW.event_type = 'delivery_attempted' AND v_current_status IN ('picked_up','in_transit') THEN
    v_next_status := 'delivery_attempted';
  ELSIF NEW.event_type = 'delivered' AND v_current_status IN ('picked_up','in_transit','delivery_attempted') THEN
    v_next_status := 'delivered';
  ELSIF NEW.event_type = 'failed_delivery' AND v_current_status IN ('picked_up','in_transit','delivery_attempted') THEN
    v_next_status := 'failed_delivery';
  ELSE
    RAISE EXCEPTION 'Invalid delivery tracking transition from % using %', v_current_status, NEW.event_type;
  END IF;

  UPDATE public.bookings
  SET delivery_status = v_next_status
  WHERE id = NEW.booking_id;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_timovo_apply_delivery_tracking_event ON public.delivery_tracking_events;
CREATE TRIGGER trg_timovo_apply_delivery_tracking_event
BEFORE INSERT ON public.delivery_tracking_events
FOR EACH ROW
EXECUTE FUNCTION public.timovo_apply_delivery_tracking_event();

REVOKE ALL ON FUNCTION public.timovo_set_initial_delivery_status() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.timovo_apply_delivery_tracking_event() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.delivery_tracking_events FROM PUBLIC, anon, authenticated;\nGRANT SELECT, INSERT ON public.delivery_tracking_events TO authenticated;

  AND EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id::text = split_part(storage.objects.name, '/', 1)
      AND b.driver_id = (SELECT auth.uid())
      AND b.service_type IN ('express','logistics')
      AND b.status IN ('accepted','arrived','in_progress')
  )
);

ALTER TABLE public.delivery_tracking_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Delivery participants read tracking events" ON public.delivery_tracking_events;
CREATE POLICY "Delivery participants read tracking events"
ON public.delivery_tracking_events
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.id = delivery_tracking_events.booking_id
      AND (b.customer_id = (SELECT auth.uid()) OR b.driver_id = (SELECT auth.uid()))
      AND b.service_type IN ('express','logistics')
  )
);

DROP POLICY IF EXISTS "Assigned delivery drivers record tracking events" ON public.delivery_tracking_events;
CREATE POLICY "Assigned delivery drivers record tracking events"
ON public.delivery_tracking_events
FOR INSERT
TO authenticated
WITH CHECK (
  actor_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1
    FROM public.bookings b
    WHERE b.id = delivery_tracking_events.booking_id
      AND b.driver_id = (SELECT auth.uid())
      AND b.service_type IN ('express','logistics')
      AND b.status IN ('accepted','arrived','in_progress')
  )
);

-- Enforce delivery progression and keep the booking's current delivery status
-- transactionally aligned with its append-only tracking history.
CREATE OR REPLACE FUNCTION public.timovo_apply_delivery_tracking_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_current_status text;
  v_booking_service text;
  v_booking_driver uuid;
  v_booking_status text;
  v_next_status text;
BEGIN
  SELECT b.delivery_status, b.service_type, b.driver_id, b.status
    INTO v_current_status, v_booking_service, v_booking_driver, v_booking_status
  FROM public.bookings b
  WHERE b.id = NEW.booking_id
  FOR UPDATE;

  IF NOT FOUND OR v_booking_service NOT IN ('express','logistics') THEN
    RAISE EXCEPTION 'Tracking events are only available for active delivery bookings';
  END IF;

  IF NEW.actor_id IS DISTINCT FROM v_booking_driver
     OR NEW.actor_id IS DISTINCT FROM auth.uid()
     OR v_booking_status NOT IN ('accepted','arrived','in_progress') THEN
    RAISE EXCEPTION 'Only the assigned driver can update an active delivery';
  END IF;

  IF NEW.event_type = 'picked_up' AND v_current_status = 'awaiting_pickup' THEN
    v_next_status := 'picked_up';
  ELSIF NEW.event_type = 'in_transit' AND v_current_status = 'picked_up' THEN
    v_next_status := 'in_transit';
  ELSIF NEW.event_type = 'delivery_attempted' AND v_current_status IN ('picked_up','in_transit') THEN
    v_next_status := 'delivery_attempted';
  ELSIF NEW.event_type = 'delivered' AND v_current_status IN ('picked_up','in_transit','delivery_attempted') THEN
    v_next_status := 'delivered';
  ELSIF NEW.event_type = 'failed_delivery' AND v_current_status IN ('picked_up','in_transit','delivery_attempted') THEN
    v_next_status := 'failed_delivery';
  ELSE
    RAISE EXCEPTION 'Invalid delivery tracking transition from % using %', v_current_status, NEW.event_type;
  END IF;

  UPDATE public.bookings
  SET delivery_status = v_next_status
  WHERE id = NEW.booking_id;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_timovo_apply_delivery_tracking_event ON public.delivery_tracking_events;
CREATE TRIGGER trg_timovo_apply_delivery_tracking_event
BEFORE INSERT ON public.delivery_tracking_events
FOR EACH ROW
EXECUTE FUNCTION public.timovo_apply_delivery_tracking_event();

REVOKE ALL ON FUNCTION public.timovo_set_initial_delivery_status() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.timovo_apply_delivery_tracking_event() FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT ON public.delivery_tracking_events TO authenticated;
