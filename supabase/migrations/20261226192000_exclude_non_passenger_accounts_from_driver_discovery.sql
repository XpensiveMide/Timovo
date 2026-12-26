-- Prevent driver/admin accounts whose profile.role is "customer" from using
-- the passenger-only nearby-driver discovery SECURITY DEFINER RPC.
-- Preserve the existing response shape, eligibility checks and authenticated grant.

CREATE OR REPLACE FUNCTION public.customer_find_nearby_drivers(
  p_latitude double precision,
  p_longitude double precision,
  p_radius_m integer,
  p_state text,
  p_city text,
  p_vehicle_category text
)
RETURNS TABLE (
  driver_name text,
  avatar_url text,
  approximate_latitude double precision,
  approximate_longitude double precision,
  distance_m integer,
  vehicle_type text,
  vehicle_make text,
  vehicle_model text,
  vehicle_color text,
  location_updated_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.'
      USING ERRCODE = '42501';
  END IF;

  IF auth.uid() IS NULL
     OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = auth.uid())
     OR EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = auth.uid())
     OR NOT EXISTS (
       SELECT 1 FROM public.profiles p
       WHERE p.id = auth.uid() AND p.role = 'customer'
     ) THEN
    RAISE EXCEPTION 'Only passenger accounts can discover nearby drivers'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  WITH eligible AS (
    SELECT
      d.id AS driver_id,
      p.full_name AS driver_name,
      p.avatar_url,
      dp.latitude,
      dp.longitude,
      dp.updated_at,
      v.vehicle_type,
      v.make,
      v.model,
      v.color,
      (6371000 * 2 * asin(sqrt(
        power(sin(radians(dp.latitude - p_latitude) / 2), 2)
        + cos(radians(p_latitude)) * cos(radians(dp.latitude))
        * power(sin(radians(dp.longitude - p_longitude) / 2), 2)
      ))) AS distance_m
    FROM public.driver_presence dp
    JOIN public.drivers d ON d.id = dp.driver_id
    JOIN public.profiles p ON p.id = d.id
    JOIN LATERAL (
      SELECT vv.vehicle_type, vv.make, vv.model, vv.color
      FROM public.vehicles vv
      WHERE vv.driver_id = d.id
        AND vv.verification_status = 'approved'
        AND public.vehicle_has_current_documents(vv.id)
        AND vv.vehicle_type = p_vehicle_category
      ORDER BY vv.verified_at DESC NULLS LAST, vv.created_at DESC
      LIMIT 1
    ) v ON true
    WHERE d.verification_status = 'approved'
      AND public.driver_has_current_license(d.id)
      AND d.is_available = true
      AND dp.updated_at >= pg_catalog.now() - interval '90 seconds'
      AND (p_state IS NULL OR lower(d.operating_state) = lower(p_state))
      AND (p_city IS NULL OR lower(d.operating_city) = lower(p_city))
      AND EXISTS (
        SELECT 1 FROM public.service_cities sc
        WHERE sc.is_active = true
          AND sc.country = 'Nigeria'
          AND lower(sc.state) = lower(d.operating_state)
          AND lower(sc.city) = lower(d.operating_city)
      )
      AND NOT EXISTS (
        SELECT 1 FROM public.bookings b
        WHERE b.driver_id = d.id
          AND b.status IN ('accepted','arrived','in_progress')
      )
  )
  SELECT
    e.driver_name,
    e.avatar_url,
    round(e.latitude::numeric, 3)::double precision,
    round(e.longitude::numeric, 3)::double precision,
    round(e.distance_m)::integer,
    e.vehicle_type,
    e.make,
    e.model,
    e.color,
    e.updated_at
  FROM eligible e
  WHERE p_latitude BETWEEN -90 AND 90
    AND p_longitude BETWEEN -180 AND 180
    AND p_radius_m BETWEEN 500 AND 15000
    AND p_vehicle_category IN ('motorcycle','car','van','truck')
    AND e.distance_m <= p_radius_m
  ORDER BY e.distance_m ASC, e.driver_id ASC
  LIMIT 30;
END;
$function$;

REVOKE ALL ON FUNCTION public.customer_find_nearby_drivers(
  double precision, double precision, integer, text, text, text
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_find_nearby_drivers(
  double precision, double precision, integer, text, text, text
) TO authenticated;

COMMENT ON FUNCTION public.customer_find_nearby_drivers(
  double precision, double precision, integer, text, text, text
) IS 'Passenger-only nearby driver discovery. Explicitly excludes driver and administrator accounts even if their profile role is customer; returns approximate rather than precise driver coordinates.';
