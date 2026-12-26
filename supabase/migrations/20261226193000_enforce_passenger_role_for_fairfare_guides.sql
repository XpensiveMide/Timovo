-- Ensure customer-only FairFare market summaries cannot be queried by
-- driver/admin identities that also have a customer-marked profile.

CREATE OR REPLACE FUNCTION public.customer_get_fair_fare_guide(
  p_pickup text,
  p_destination text,
  p_city text,
  p_state text,
  p_service_type text,
  p_vehicle_type text
)
RETURNS TABLE (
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
    RAISE EXCEPTION 'Only passenger accounts can view FairFare market guidance'
      USING ERRCODE = '42501';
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
  ), stats AS (
    SELECT count(*)::integer AS n,
      percentile_cont(0.25) within group (order by agreed_fare) AS q1,
      percentile_cont(0.50) within group (order by agreed_fare) AS med,
      percentile_cont(0.75) within group (order by agreed_fare) AS q3
    FROM comparable
  )
  SELECT
    s.n >= 10,
    s.n,
    CASE WHEN s.n >= 10 THEN round(s.q1::numeric, 2) ELSE NULL END,
    CASE WHEN s.n >= 10 THEN round(s.med::numeric, 2) ELSE NULL END,
    CASE WHEN s.n >= 10 THEN round(s.q3::numeric, 2) ELSE NULL END,
    'NGN'::text,
    90
  FROM stats s;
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
RETURNS TABLE (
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
    RAISE EXCEPTION 'Only passenger accounts can view FairFare market guidance'
      USING ERRCODE = '42501';
  END IF;

  IF p_journey_type NOT IN ('local', 'intercity')
     OR (p_journey_type = 'intercity'
       AND (NULLIF(BTRIM(p_destination_city), '') IS NULL
         OR NULLIF(BTRIM(p_destination_state), '') IS NULL)) THEN
    RAISE EXCEPTION 'Choose a valid local or intercity journey';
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
  ), stats AS (
    SELECT count(*)::integer AS n,
      percentile_cont(0.25) within group (order by agreed_fare) AS q1,
      percentile_cont(0.50) within group (order by agreed_fare) AS med,
      percentile_cont(0.75) within group (order by agreed_fare) AS q3
    FROM comparable
  )
  SELECT
    s.n >= 10,
    s.n,
    CASE WHEN s.n >= 10 THEN round(s.q1::numeric, 2) ELSE NULL END,
    CASE WHEN s.n >= 10 THEN round(s.med::numeric, 2) ELSE NULL END,
    CASE WHEN s.n >= 10 THEN round(s.q3::numeric, 2) ELSE NULL END,
    'NGN'::text,
    90
  FROM stats s;
END;
$function$;

REVOKE ALL ON FUNCTION public.customer_get_fair_fare_guide(
  text, text, text, text, text, text
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_get_fair_fare_guide(
  text, text, text, text, text, text
) TO authenticated;

REVOKE ALL ON FUNCTION public.customer_get_fair_fare_guide_v2(
  text, text, text, text, text, text, text, text, text
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_get_fair_fare_guide_v2(
  text, text, text, text, text, text, text, text, text
) TO authenticated;
