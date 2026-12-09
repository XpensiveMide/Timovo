-- REVIEW-ONLY PROPOSAL. DO NOT RUN AGAINST PRODUCTION.
-- Target: isolated TIMOVO Supabase environment only, after backup/restore gates pass.
-- Adds service-specific booking details, separately protected recipient contacts,
-- and one authenticated SECURITY INVOKER RPC for atomic booking + details creation.
-- No existing booking columns, RLS policies, or driver-offer functions are altered.

BEGIN;

-- Internal idempotency ledger. Do not add this schema to exposed Data API schemas.
CREATE SCHEMA timovo_private;
REVOKE ALL ON SCHEMA timovo_private FROM PUBLIC, anon, service_role;
GRANT USAGE ON SCHEMA timovo_private TO authenticated;

CREATE TABLE public.booking_service_details (
  booking_id uuid PRIMARY KEY
    REFERENCES public.bookings(id) ON DELETE RESTRICT,
  service_type text NOT NULL
    CHECK (service_type IN ('ride','express','logistics','executive','business')),
  schema_version smallint NOT NULL DEFAULT 1
    CHECK (schema_version = 1),

  passenger_count integer,
  accessibility_notes varchar(500),

  parcel_description varchar(1000),
  parcel_weight_kg numeric(10,2),
  parcel_length_cm numeric(10,2),
  parcel_width_cm numeric(10,2),
  parcel_height_cm numeric(10,2),

  cargo_description varchar(1000),
  cargo_weight_kg numeric(10,2),
  cargo_length_cm numeric(10,2),
  cargo_width_cm numeric(10,2),
  cargo_height_cm numeric(10,2),

  loading_required boolean,
  unloading_required boolean,
  collection_window_start timestamptz,
  collection_window_end timestamptz,
  proof_of_delivery_required boolean,
  handling_instructions varchar(1000),
  executive_requirements varchar(1000),

  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now(),

  CONSTRAINT booking_service_details_booking_service_unique
    UNIQUE (booking_id, service_type),

  CONSTRAINT booking_service_details_text_not_blank_check
    CHECK (
      (accessibility_notes IS NULL OR pg_catalog.btrim(accessibility_notes) <> '')
      AND (parcel_description IS NULL OR pg_catalog.btrim(parcel_description) <> '')
      AND (cargo_description IS NULL OR pg_catalog.btrim(cargo_description) <> '')
      AND (handling_instructions IS NULL OR pg_catalog.btrim(handling_instructions) <> '')
      AND (executive_requirements IS NULL OR pg_catalog.btrim(executive_requirements) <> '')
    ),

  CONSTRAINT booking_service_details_passenger_count_check
    CHECK (passenger_count IS NULL OR passenger_count > 0),

  CONSTRAINT booking_service_details_parcel_weight_check
    CHECK (parcel_weight_kg IS NULL OR
      (parcel_weight_kg > 0 AND parcel_weight_kg < 'Infinity'::numeric)),
  CONSTRAINT booking_service_details_parcel_dimensions_check
    CHECK (
      (parcel_length_cm IS NULL AND parcel_width_cm IS NULL AND parcel_height_cm IS NULL)
      OR
      (parcel_length_cm > 0 AND parcel_length_cm < 'Infinity'::numeric
       AND parcel_width_cm > 0 AND parcel_width_cm < 'Infinity'::numeric
       AND parcel_height_cm > 0 AND parcel_height_cm < 'Infinity'::numeric)
    ),

  CONSTRAINT booking_service_details_cargo_weight_check
    CHECK (cargo_weight_kg IS NULL OR
      (cargo_weight_kg > 0 AND cargo_weight_kg < 'Infinity'::numeric)),
  CONSTRAINT booking_service_details_cargo_dimensions_check
    CHECK (
      (cargo_length_cm IS NULL AND cargo_width_cm IS NULL AND cargo_height_cm IS NULL)
      OR
      (cargo_length_cm > 0 AND cargo_length_cm < 'Infinity'::numeric
       AND cargo_width_cm > 0 AND cargo_width_cm < 'Infinity'::numeric
       AND cargo_height_cm > 0 AND cargo_height_cm < 'Infinity'::numeric)
    ),

  CONSTRAINT booking_service_details_collection_window_check
    CHECK (
      (collection_window_start IS NULL AND collection_window_end IS NULL)
      OR
      (collection_window_start IS NOT NULL
       AND collection_window_end IS NOT NULL
       AND collection_window_end > collection_window_start)
    ),

  CONSTRAINT booking_service_details_service_fields_check CHECK (
    (
      service_type = 'ride'
      AND passenger_count IS NOT NULL
      AND parcel_description IS NULL AND parcel_weight_kg IS NULL
      AND parcel_length_cm IS NULL AND parcel_width_cm IS NULL AND parcel_height_cm IS NULL
      AND cargo_description IS NULL AND cargo_weight_kg IS NULL
      AND cargo_length_cm IS NULL AND cargo_width_cm IS NULL AND cargo_height_cm IS NULL
      AND loading_required IS NULL AND unloading_required IS NULL
      AND collection_window_start IS NULL AND collection_window_end IS NULL
      AND proof_of_delivery_required IS NULL
      AND handling_instructions IS NULL AND executive_requirements IS NULL
    )
    OR
    (
      service_type = 'express'
      AND parcel_description IS NOT NULL
      AND passenger_count IS NULL AND accessibility_notes IS NULL
      AND cargo_description IS NULL AND cargo_weight_kg IS NULL
      AND cargo_length_cm IS NULL AND cargo_width_cm IS NULL AND cargo_height_cm IS NULL
      AND loading_required IS NULL AND unloading_required IS NULL
      AND collection_window_start IS NULL AND collection_window_end IS NULL
      AND proof_of_delivery_required IS NULL
      AND executive_requirements IS NULL
    )
    OR
    (
      service_type = 'logistics'
      AND cargo_description IS NOT NULL
      AND passenger_count IS NULL AND accessibility_notes IS NULL
      AND parcel_description IS NULL AND parcel_weight_kg IS NULL
      AND parcel_length_cm IS NULL AND parcel_width_cm IS NULL AND parcel_height_cm IS NULL
      AND proof_of_delivery_required IS NULL
      AND executive_requirements IS NULL
    )
    OR
    (
      service_type = 'executive'
      AND passenger_count IS NULL AND accessibility_notes IS NULL
      AND parcel_description IS NULL AND parcel_weight_kg IS NULL
      AND parcel_length_cm IS NULL AND parcel_width_cm IS NULL AND parcel_height_cm IS NULL
      AND cargo_description IS NULL AND cargo_weight_kg IS NULL
      AND cargo_length_cm IS NULL AND cargo_width_cm IS NULL AND cargo_height_cm IS NULL
      AND loading_required IS NULL AND unloading_required IS NULL
      AND collection_window_start IS NULL AND collection_window_end IS NULL
      AND proof_of_delivery_required IS NULL AND handling_instructions IS NULL
    )
    OR
    (
      service_type = 'business'
      AND passenger_count IS NULL AND accessibility_notes IS NULL
      AND parcel_description IS NULL AND parcel_weight_kg IS NULL
      AND parcel_length_cm IS NULL AND parcel_width_cm IS NULL AND parcel_height_cm IS NULL
      AND executive_requirements IS NULL
    )
  )
);

CREATE TABLE public.booking_service_recipient_contacts (
  booking_id uuid NOT NULL,
  service_type text NOT NULL CHECK (service_type IN ('express','business')),
  recipient_name varchar(120) NOT NULL CHECK (pg_catalog.btrim(recipient_name) <> ''),
  recipient_phone varchar(16) NOT NULL
    CHECK (recipient_phone ~ '^\\+[1-9][0-9]{7,14}$'),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  PRIMARY KEY (booking_id),
  CONSTRAINT booking_service_recipient_contacts_details_fk
    FOREIGN KEY (booking_id, service_type)
    REFERENCES public.booking_service_details(booking_id, service_type)
    ON DELETE RESTRICT
);

CREATE TABLE timovo_private.booking_creation_idempotency (
  customer_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  idempotency_key uuid NOT NULL,
  request_fingerprint text NOT NULL CHECK (request_fingerprint ~ '^[0-9a-f]{32}$'),
  booking_id uuid NOT NULL REFERENCES public.bookings(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  PRIMARY KEY (customer_id, idempotency_key),
  UNIQUE (booking_id)
);

CREATE INDEX booking_service_details_service_type_idx
  ON public.booking_service_details(service_type, booking_id);

ALTER TABLE public.booking_service_details ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.booking_service_recipient_contacts ENABLE ROW LEVEL SECURITY;
ALTER TABLE timovo_private.booking_creation_idempotency ENABLE ROW LEVEL SECURITY;

-- Booking details follow the existing bookings SELECT visibility model:
-- customer, assigned driver, or eligible local driver. Recipient contacts do not.
CREATE POLICY booking_service_details_visible_with_parent_booking
ON public.booking_service_details
FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id = booking_service_details.booking_id
  )
);

CREATE POLICY booking_service_details_customer_insert_pending
ON public.booking_service_details
FOR INSERT TO authenticated
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id = booking_service_details.booking_id
      AND b.customer_id = (SELECT auth.uid())
      AND b.status = 'pending'
      AND b.driver_id IS NULL
      AND NOT EXISTS (
        SELECT 1 FROM public.driver_offers o WHERE o.booking_id = b.id
      )
  )
);

CREATE POLICY booking_service_details_customer_update_before_offer
ON public.booking_service_details
FOR UPDATE TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id = booking_service_details.booking_id
      AND b.customer_id = (SELECT auth.uid())
      AND b.status = 'pending'
      AND b.driver_id IS NULL
      AND NOT EXISTS (
        SELECT 1 FROM public.driver_offers o WHERE o.booking_id = b.id
      )
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id = booking_service_details.booking_id
      AND b.customer_id = (SELECT auth.uid())
      AND b.status = 'pending'
      AND b.driver_id IS NULL
      AND NOT EXISTS (
        SELECT 1 FROM public.driver_offers o WHERE o.booking_id = b.id
      )
  )
);

-- Customers can read their own recipient contact. The assigned driver can
-- read it only after the trip is in_progress (proposed safe disclosure stage).
CREATE POLICY booking_recipient_contact_customer_read
ON public.booking_service_recipient_contacts
FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id = booking_service_recipient_contacts.booking_id
      AND b.customer_id = (SELECT auth.uid())
  )
);

CREATE POLICY booking_recipient_contact_assigned_driver_read_in_progress
ON public.booking_service_recipient_contacts
FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id = booking_service_recipient_contacts.booking_id
      AND b.driver_id = (SELECT auth.uid())
      AND b.status = 'in_progress'
  )
);

CREATE POLICY booking_recipient_contact_customer_insert_pending
ON public.booking_service_recipient_contacts
FOR INSERT TO authenticated
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id = booking_service_recipient_contacts.booking_id
      AND b.customer_id = (SELECT auth.uid())
      AND b.status = 'pending'
      AND b.driver_id IS NULL
      AND NOT EXISTS (
        SELECT 1 FROM public.driver_offers o WHERE o.booking_id = b.id
      )
  )
);

CREATE POLICY booking_recipient_contact_customer_update_before_offer
ON public.booking_service_recipient_contacts
FOR UPDATE TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id = booking_service_recipient_contacts.booking_id
      AND b.customer_id = (SELECT auth.uid())
      AND b.status = 'pending'
      AND b.driver_id IS NULL
      AND NOT EXISTS (
        SELECT 1 FROM public.driver_offers o WHERE o.booking_id = b.id
      )
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id = booking_service_recipient_contacts.booking_id
      AND b.customer_id = (SELECT auth.uid())
      AND b.status = 'pending'
      AND b.driver_id IS NULL
      AND NOT EXISTS (
        SELECT 1 FROM public.driver_offers o WHERE o.booking_id = b.id
      )
  )
);

CREATE POLICY booking_creation_idempotency_customer_read
ON timovo_private.booking_creation_idempotency
FOR SELECT TO authenticated
USING (customer_id = (SELECT auth.uid()));

CREATE POLICY booking_creation_idempotency_customer_insert
ON timovo_private.booking_creation_idempotency
FOR INSERT TO authenticated
WITH CHECK (customer_id = (SELECT auth.uid()));

-- These two narrowly scoped trigger functions use SECURITY DEFINER only because
-- authenticated customers have no UPDATE privilege on bookings and PostgreSQL
-- requires it for SELECT ... FOR UPDATE. They validate auth.uid(), lock only the
-- referenced parent booking, use an empty search_path, and have EXECUTE revoked
-- from every API role. The existing driver-offer trigger locks that same parent first.
CREATE FUNCTION public.guard_booking_service_details()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_customer_id uuid;
  v_parent_service_type text;
  v_parent_status text;
  v_parent_driver_id uuid;
BEGIN
  IF TG_OP = 'UPDATE' AND (
    NEW.booking_id IS DISTINCT FROM OLD.booking_id
    OR NEW.service_type IS DISTINCT FROM OLD.service_type
    OR NEW.schema_version IS DISTINCT FROM OLD.schema_version
    OR NEW.created_at IS DISTINCT FROM OLD.created_at
  ) THEN
    RAISE EXCEPTION 'Booking detail identity and version are immutable';
  END IF;

  SELECT b.customer_id, b.service_type, b.status, b.driver_id
    INTO v_customer_id, v_parent_service_type, v_parent_status, v_parent_driver_id
  FROM public.bookings b
  WHERE b.id = NEW.booking_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Parent booking does not exist';
  END IF;

  IF v_customer_id IS DISTINCT FROM (SELECT auth.uid())
     OR v_parent_service_type IS DISTINCT FROM NEW.service_type
     OR v_parent_status IS DISTINCT FROM 'pending'
     OR v_parent_driver_id IS NOT NULL THEN
    RAISE EXCEPTION 'Service details can only be saved by the booking customer while pending';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.driver_offers o WHERE o.booking_id = NEW.booking_id
  ) THEN
    RAISE EXCEPTION 'Service details are locked after a driver offer is submitted';
  END IF;

  NEW.updated_at := pg_catalog.now();
  RETURN NEW;
END;
$function$;

CREATE TRIGGER guard_booking_service_details_trigger
BEFORE INSERT OR UPDATE ON public.booking_service_details
FOR EACH ROW EXECUTE FUNCTION public.guard_booking_service_details();

CREATE FUNCTION public.guard_booking_recipient_contact()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_customer_id uuid;
  v_parent_status text;
  v_parent_driver_id uuid;
BEGIN
  IF TG_OP = 'UPDATE' AND (
    NEW.booking_id IS DISTINCT FROM OLD.booking_id
    OR NEW.service_type IS DISTINCT FROM OLD.service_type
    OR NEW.created_at IS DISTINCT FROM OLD.created_at
  ) THEN
    RAISE EXCEPTION 'Recipient contact identity is immutable';
  END IF;

  SELECT b.customer_id, b.status, b.driver_id
    INTO v_customer_id, v_parent_status, v_parent_driver_id
  FROM public.bookings b
  WHERE b.id = NEW.booking_id
  FOR UPDATE;

  IF NOT FOUND
     OR v_customer_id IS DISTINCT FROM (SELECT auth.uid())
     OR v_parent_status IS DISTINCT FROM 'pending'
     OR v_parent_driver_id IS NOT NULL
     OR NOT EXISTS (
       SELECT 1 FROM public.booking_service_details d
       WHERE d.booking_id = NEW.booking_id
         AND d.service_type = NEW.service_type
         AND d.service_type IN ('express','business')
     ) THEN
    RAISE EXCEPTION 'Recipient contact can only be saved by the customer for a pending delivery booking';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.driver_offers o WHERE o.booking_id = NEW.booking_id
  ) THEN
    RAISE EXCEPTION 'Recipient contact is locked after a driver offer is submitted';
  END IF;

  NEW.updated_at := pg_catalog.now();
  RETURN NEW;
END;
$function$;

CREATE TRIGGER guard_booking_recipient_contact_trigger
BEFORE INSERT OR UPDATE ON public.booking_service_recipient_contacts
FOR EACH ROW EXECUTE FUNCTION public.guard_booking_recipient_contact();

-- Idempotent atomic creation. SECURITY INVOKER preserves bookings RLS and
-- existing INSERT triggers; no caller-supplied customer_id is accepted.
CREATE FUNCTION public.create_customer_booking_with_details(
  p_service_type text,
  p_pickup text,
  p_destination text,
  p_city text,
  p_state text,
  p_vehicle_type text,
  p_currency text,
  p_details jsonb,
  p_idempotency_key uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $function$
DECLARE
  v_customer_id uuid := (SELECT auth.uid());
  v_city text;
  v_state text;
  v_currency text;
  v_allowed_keys text[];
  v_bad_key text;
  v_fingerprint text;
  v_existing timovo_private.booking_creation_idempotency%rowtype;
  v_booking_id uuid;
  v_booking_status text;
  v_recipient_name text;
  v_recipient_phone text;
BEGIN
  IF v_customer_id IS NULL THEN
    RAISE EXCEPTION 'Sign in before creating a booking';
  END IF;

  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'A request idempotency key is required';
  END IF;

  IF p_service_type IS NULL OR p_service_type NOT IN ('ride','express','logistics','executive','business') THEN
    RAISE EXCEPTION 'Unsupported service type';
  END IF;

  IF p_details IS NULL OR pg_catalog.jsonb_typeof(p_details) <> 'object' THEN
    RAISE EXCEPTION 'Service details must be a JSON object';
  END IF;

  IF p_pickup IS NULL OR pg_catalog.length(pg_catalog.btrim(p_pickup)) = 0
     OR pg_catalog.length(p_pickup) > 300
     OR p_destination IS NULL OR pg_catalog.length(pg_catalog.btrim(p_destination)) = 0
     OR pg_catalog.length(p_destination) > 300
     OR p_city IS NULL OR pg_catalog.length(pg_catalog.btrim(p_city)) = 0
     OR p_state IS NULL OR pg_catalog.length(pg_catalog.btrim(p_state)) = 0
     OR pg_catalog.length(pg_catalog.btrim(p_city)) > 100
     OR pg_catalog.length(pg_catalog.btrim(p_state)) > 100
     OR (p_vehicle_type IS NOT NULL AND pg_catalog.length(p_vehicle_type) > 80) THEN
    RAISE EXCEPTION 'Check the pickup, destination, city, state and vehicle details';
  END IF;

  v_currency := pg_catalog.upper(pg_catalog.btrim(COALESCE(NULLIF(p_currency,''),'NGN')));
  IF v_currency !~ '^[A-Z]{3}$' THEN
    RAISE EXCEPTION 'Currency must be a three-letter code';
  END IF;

  SELECT s.city, s.state INTO v_city, v_state
  FROM public.service_cities s
  WHERE pg_catalog.lower(s.city) = pg_catalog.lower(pg_catalog.btrim(p_city))
    AND pg_catalog.lower(s.state) = pg_catalog.lower(pg_catalog.btrim(p_state))
    AND s.country = 'Nigeria'
    AND s.is_active = true
  ORDER BY s.created_at
  LIMIT 1;

  IF v_city IS NULL OR v_state IS NULL THEN
    RAISE EXCEPTION 'This city is not currently active on TIMOVO';
  END IF;

  v_allowed_keys := CASE p_service_type
    WHEN 'ride' THEN ARRAY['passenger_count','accessibility_notes']
    WHEN 'express' THEN ARRAY[
      'parcel_description','parcel_weight_kg','parcel_length_cm','parcel_width_cm',
      'parcel_height_cm','handling_instructions','recipient_name','recipient_phone'
    ]
    WHEN 'logistics' THEN ARRAY[
      'cargo_description','cargo_weight_kg','cargo_length_cm','cargo_width_cm',
      'cargo_height_cm','loading_required','unloading_required',
      'collection_window_start','collection_window_end','handling_instructions'
    ]
    WHEN 'executive' THEN ARRAY['executive_requirements']
    WHEN 'business' THEN ARRAY[
      'cargo_description','cargo_weight_kg','cargo_length_cm','cargo_width_cm',
      'cargo_height_cm','loading_required','unloading_required',
      'collection_window_start','collection_window_end','proof_of_delivery_required',
      'handling_instructions','recipient_name','recipient_phone'
    ]
  END;

  SELECT k INTO v_bad_key
  FROM pg_catalog.jsonb_object_keys(p_details) AS x(k)
  WHERE NOT (k = ANY(v_allowed_keys))
  LIMIT 1;

  IF v_bad_key IS NOT NULL THEN
    RAISE EXCEPTION 'Field % is not valid for service type %', v_bad_key, p_service_type;
  END IF;

  v_recipient_name := NULLIF(pg_catalog.btrim(p_details->>'recipient_name'),'');
  v_recipient_phone := NULLIF(pg_catalog.btrim(p_details->>'recipient_phone'),'');

  IF (v_recipient_name IS NULL) <> (v_recipient_phone IS NULL) THEN
    RAISE EXCEPTION 'Provide both recipient name and recipient phone, or leave both blank';
  END IF;

  IF v_recipient_phone IS NOT NULL
     AND v_recipient_phone !~ '^\+[1-9][0-9]{7,14}$' THEN
    RAISE EXCEPTION 'Recipient phone must use international format, for example +2348012345678';
  END IF;

  v_fingerprint := pg_catalog.md5(
    pg_catalog.jsonb_build_object(
      'service_type',p_service_type,
      'pickup',pg_catalog.btrim(p_pickup),
      'destination',pg_catalog.btrim(p_destination),
      'city',v_city,
      'state',v_state,
      'vehicle_type',p_vehicle_type,
      'currency',v_currency,
      'details',p_details
    )::text
  );

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_customer_id::text || ':' || p_idempotency_key::text, 0)
  );

  SELECT * INTO v_existing
  FROM timovo_private.booking_creation_idempotency i
  WHERE i.customer_id = v_customer_id
    AND i.idempotency_key = p_idempotency_key
  FOR UPDATE;

  IF FOUND THEN
    IF v_existing.request_fingerprint IS DISTINCT FROM v_fingerprint THEN
      RAISE EXCEPTION USING
        ERRCODE = '22023',
        MESSAGE = 'This idempotency key was already used with different booking details';
    END IF;

    SELECT b.status INTO v_booking_status
    FROM public.bookings b
    WHERE b.id = v_existing.booking_id;

    RETURN pg_catalog.jsonb_build_object(
      'booking_id',v_existing.booking_id,
      'status',v_booking_status,
      'replayed',true
    );
  END IF;

  INSERT INTO public.bookings (
    customer_id, service_type, pickup, destination, city, state,
    vehicle_type, customer_offer, currency
  )
  VALUES (
    v_customer_id, p_service_type, pg_catalog.btrim(p_pickup),
    pg_catalog.btrim(p_destination), v_city, v_state,
    NULLIF(pg_catalog.btrim(p_vehicle_type),''), NULL, v_currency
  )
  RETURNING id INTO v_booking_id;

  INSERT INTO public.booking_service_details (
    booking_id, service_type, schema_version,
    passenger_count, accessibility_notes,
    parcel_description, parcel_weight_kg,
    parcel_length_cm, parcel_width_cm, parcel_height_cm,
    cargo_description, cargo_weight_kg,
    cargo_length_cm, cargo_width_cm, cargo_height_cm,
    loading_required, unloading_required,
    collection_window_start, collection_window_end,
    proof_of_delivery_required, handling_instructions, executive_requirements
  )
  VALUES (
    v_booking_id, p_service_type, 1,
    NULLIF(p_details->>'passenger_count','')::integer,
    NULLIF(pg_catalog.btrim(p_details->>'accessibility_notes'),''),
    NULLIF(pg_catalog.btrim(p_details->>'parcel_description'),''),
    NULLIF(p_details->>'parcel_weight_kg','')::numeric,
    NULLIF(p_details->>'parcel_length_cm','')::numeric,
    NULLIF(p_details->>'parcel_width_cm','')::numeric,
    NULLIF(p_details->>'parcel_height_cm','')::numeric,
    NULLIF(pg_catalog.btrim(p_details->>'cargo_description'),''),
    NULLIF(p_details->>'cargo_weight_kg','')::numeric,
    NULLIF(p_details->>'cargo_length_cm','')::numeric,
    NULLIF(p_details->>'cargo_width_cm','')::numeric,
    NULLIF(p_details->>'cargo_height_cm','')::numeric,
    CASE WHEN p_service_type IN ('logistics','business')
      THEN COALESCE(NULLIF(p_details->>'loading_required','')::boolean,false) END,
    CASE WHEN p_service_type IN ('logistics','business')
      THEN COALESCE(NULLIF(p_details->>'unloading_required','')::boolean,false) END,
    CASE WHEN p_service_type IN ('logistics','business')
      THEN NULLIF(p_details->>'collection_window_start','')::timestamptz END,
    CASE WHEN p_service_type IN ('logistics','business')
      THEN NULLIF(p_details->>'collection_window_end','')::timestamptz END,
    CASE WHEN p_service_type = 'business'
      THEN COALESCE(NULLIF(p_details->>'proof_of_delivery_required','')::boolean,false) END,
    CASE WHEN p_service_type IN ('express','logistics','business')
      THEN NULLIF(pg_catalog.btrim(p_details->>'handling_instructions'),'') END,
    NULLIF(pg_catalog.btrim(p_details->>'executive_requirements'),'')
  );

  IF v_recipient_name IS NOT NULL THEN
    INSERT INTO public.booking_service_recipient_contacts (
      booking_id, service_type, recipient_name, recipient_phone
    )
    VALUES (v_booking_id,p_service_type,v_recipient_name,v_recipient_phone);
  END IF;

  INSERT INTO timovo_private.booking_creation_idempotency (
    customer_id,idempotency_key,request_fingerprint,booking_id
  )
  VALUES (v_customer_id,p_idempotency_key,v_fingerprint,v_booking_id);

  RETURN pg_catalog.jsonb_build_object(
    'booking_id',v_booking_id,
    'status','pending',
    'replayed',false
  );
END;
$function$;

-- Explicit API grants are required. RLS then limits visible rows.
REVOKE ALL ON TABLE public.booking_service_details
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON TABLE public.booking_service_recipient_contacts
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON TABLE timovo_private.booking_creation_idempotency
  FROM PUBLIC, anon, authenticated, service_role;

GRANT SELECT, INSERT ON TABLE public.booking_service_details TO authenticated;
GRANT UPDATE (
  passenger_count, accessibility_notes,
  parcel_description, parcel_weight_kg, parcel_length_cm, parcel_width_cm, parcel_height_cm,
  cargo_description, cargo_weight_kg, cargo_length_cm, cargo_width_cm, cargo_height_cm,
  loading_required, unloading_required, collection_window_start, collection_window_end,
  proof_of_delivery_required, handling_instructions, executive_requirements
) ON TABLE public.booking_service_details TO authenticated;

GRANT SELECT, INSERT ON TABLE public.booking_service_recipient_contacts TO authenticated;
GRANT UPDATE (recipient_name, recipient_phone)
  ON TABLE public.booking_service_recipient_contacts TO authenticated;

GRANT SELECT, INSERT ON TABLE timovo_private.booking_creation_idempotency TO authenticated;

REVOKE ALL ON FUNCTION public.guard_booking_service_details()
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.guard_booking_recipient_contact()
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.create_customer_booking_with_details(
  text,text,text,text,text,text,text,jsonb,uuid
) FROM PUBLIC, anon, service_role;

GRANT EXECUTE ON FUNCTION public.create_customer_booking_with_details(
  text,text,text,text,text,text,text,jsonb,uuid
) TO authenticated;

COMMIT;
