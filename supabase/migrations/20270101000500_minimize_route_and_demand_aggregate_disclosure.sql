-- Suppress exact route sample counts below the FairFare minimum cohort.
-- Suppress all demand counts whenever any service bucket could be inferred below
-- the threshold by subtracting visible categories from the total.

CREATE OR REPLACE FUNCTION public.customer_get_fair_fare_guide(
  p_pickup text,
  p_destination text,
  p_city text,
  p_state text,
  p_service_type text,
  p_vehicle_type text
)
RETURNS TABLE(
  available boolean,
  sample_count integer,
  lower_fare numeric,
  typical_fare numeric,
  upper_fare numeric,
  currency text,
  sample_window_days integer
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  WITH comparable AS (
    SELECT b.agreed_fare
    FROM public.bookings b
    WHERE b.status = 'completed'
      AND b.agreed_fare IS NOT NULL
      AND b.currency = 'NGN'
      AND b.trip_completed_at >= pg_catalog.now() - interval '90 days'
      AND lower(regexp_replace(trim(b.pickup), '[[:space:]]+', ' ', 'g')) =
          lower(regexp_replace(trim(p_pickup), '[[:space:]]+', ' ', 'g'))
      AND lower(regexp_replace(trim(b.destination), '[[:space:]]+', ' ', 'g')) =
          lower(regexp_replace(trim(p_destination), '[[:space:]]+', ' ', 'g'))
      AND lower(b.city) = lower(p_city)
      AND lower(coalesce(b.state, '')) = lower(coalesce(p_state, ''))
      AND b.service_type = p_service_type
      AND lower(coalesce(b.vehicle_type, '')) = lower(coalesce(p_vehicle_type, ''))
  ),
  stats AS (
    SELECT count(*)::integer AS n,
      percentile_cont(0.25) within group (order by agreed_fare) AS q1,
      percentile_cont(0.50) within group (order by agreed_fare) AS med,
      percentile_cont(0.75) within group (order by agreed_fare) AS q3
    FROM comparable
  )
  SELECT
    (s.n >= 10 AND auth.uid() IS NOT NULL AND EXISTS (
      SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'customer'
    )) AS available,
    CASE WHEN s.n >= 10 THEN s.n ELSE NULL END,
    CASE WHEN s.n >= 10 THEN round(s.q1::numeric, 2) ELSE NULL END,
    CASE WHEN s.n >= 10 THEN round(s.med::numeric, 2) ELSE NULL END,
    CASE WHEN s.n >= 10 THEN round(s.q3::numeric, 2) ELSE NULL END,
    'NGN'::text,
    90
  FROM stats s
  WHERE auth.uid() IS NOT NULL
    AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'customer');
END;
$function$;

CREATE OR REPLACE FUNCTION public.customer_get_fair_fare_guide_v2(
  p_pickup text,
  p_destination text,
  p_city text,
  p_state text,
  p_service_type text,
  p_vehicle_type text,
  p_journey_type text,
  p_destination_city text,
  p_destination_state text
)
RETURNS TABLE(
  available boolean,
  sample_count integer,
  lower_fare numeric,
  typical_fare numeric,
  upper_fare numeric,
  currency text,
  sample_window_days integer
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  WITH comparable AS (
    SELECT b.agreed_fare
    FROM public.bookings b
    WHERE b.status = 'completed'
      AND b.agreed_fare IS NOT NULL
      AND b.currency = 'NGN'
      AND b.trip_completed_at >= pg_catalog.now() - interval '90 days'
      AND lower(regexp_replace(trim(b.pickup), '[[:space:]]+', ' ', 'g')) =
          lower(regexp_replace(trim(p_pickup), '[[:space:]]+', ' ', 'g'))
      AND lower(regexp_replace(trim(b.destination), '[[:space:]]+', ' ', 'g')) =
          lower(regexp_replace(trim(p_destination), '[[:space:]]+', ' ', 'g'))
      AND lower(b.city) = lower(p_city)
      AND lower(coalesce(b.state, '')) = lower(coalesce(p_state, ''))
      AND b.service_type = p_service_type
      AND lower(coalesce(b.vehicle_type, '')) = lower(coalesce(p_vehicle_type, ''))
      AND b.journey_type = p_journey_type
      AND lower(coalesce(b.destination_city, '')) = lower(coalesce(p_destination_city, ''))
      AND lower(coalesce(b.destination_state, '')) = lower(coalesce(p_destination_state, ''))
  ),
  stats AS (
    SELECT count(*)::integer AS n,
      percentile_cont(0.25) within group (order by agreed_fare) AS q1,
      percentile_cont(0.50) within group (order by agreed_fare) AS med,
      percentile_cont(0.75) within group (order by agreed_fare) AS q3
    FROM comparable
  )
  SELECT
    (s.n >= 10 AND auth.uid() IS NOT NULL AND EXISTS (
      SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'customer'
    )) AS available,
    CASE WHEN s.n >= 10 THEN s.n ELSE NULL END,
    CASE WHEN s.n >= 10 THEN round(s.q1::numeric, 2) ELSE NULL END,
    CASE WHEN s.n >= 10 THEN round(s.med::numeric, 2) ELSE NULL END,
    CASE WHEN s.n >= 10 THEN round(s.q3::numeric, 2) ELSE NULL END,
    'NGN'::text,
    90
  FROM stats s
  WHERE auth.uid() IS NOT NULL
    AND p_journey_type IN ('local', 'intercity')
    AND (p_journey_type <> 'intercity'
      OR (NULLIF(BTRIM(p_destination_city), '') IS NOT NULL
          AND NULLIF(BTRIM(p_destination_state), '') IS NOT NULL))
    AND EXISTS (
      SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'customer'
    );
END;
$function$;

CREATE OR REPLACE FUNCTION public.driver_get_local_demand_pulse()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_driver uuid := auth.uid();
  v_city text;
  v_state text;
  v_total integer;
  v_car integer;
  v_parcel integer;
  v_other integer;
  v_show_counts boolean := false;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active' USING errcode = '42501';
  END IF;
  IF v_driver IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = v_driver) THEN
    RAISE EXCEPTION 'Sign in as a registered driver' USING errcode = '42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_driver) THEN
    RAISE EXCEPTION 'This driver-only view is unavailable to administrator accounts' USING errcode = '42501';
  END IF;

  SELECT nullif(trim(d.operating_city),''), nullif(trim(d.operating_state),'')
  INTO v_city, v_state
  FROM public.drivers d
  WHERE d.id = v_driver;

  IF v_city IS NULL OR v_state IS NULL THEN
    RETURN jsonb_build_object('available',false,'reason','Set your operating town to see local demand.');
  END IF;

  SELECT count(*)::integer,
         count(*) FILTER (WHERE b.service_type = 'ride')::integer,
         count(*) FILTER (WHERE b.service_type = 'express' AND lower(coalesce(b.vehicle_type,'')) = 'motorcycle')::integer
  INTO v_total, v_car, v_parcel
  FROM public.bookings b
  WHERE lower(trim(b.city)) = lower(v_city)
    AND lower(trim(coalesce(b.state,''))) = lower(v_state)
    AND b.created_at >= pg_catalog.now() - interval '6 hours'
    AND b.status NOT IN ('cancelled','rejected','expired');

  v_other := greatest(v_total - v_car - v_parcel, 0);
  v_show_counts := v_car >= 3 AND v_parcel >= 3 AND (v_other = 0 OR v_other >= 3);

  RETURN pg_catalog.jsonb_build_object(
    'available', true,
    'city', v_city,
    'state', v_state,
    'window_hours', 6,
    'privacy_threshold', 3,
    'demand_level', CASE
      WHEN v_total < 3 THEN 'insufficient'
      WHEN v_total < 8 THEN 'steady'
      WHEN v_total < 20 THEN 'busy'
      ELSE 'high'
    END,
    'total_requests', CASE WHEN v_show_counts THEN v_total ELSE NULL END,
    'car_ride_requests', CASE WHEN v_show_counts THEN v_car ELSE NULL END,
    'motorcycle_parcel_requests', CASE WHEN v_show_counts THEN v_parcel ELSE NULL END,
    'updated_at', pg_catalog.now()
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.customer_get_fair_fare_guide(text,text,text,text,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_get_fair_fare_guide(text,text,text,text,text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.customer_get_fair_fare_guide_v2(text,text,text,text,text,text,text,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_get_fair_fare_guide_v2(text,text,text,text,text,text,text,text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.driver_get_local_demand_pulse() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_get_local_demand_pulse() TO authenticated;
