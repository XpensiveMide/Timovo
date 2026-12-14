-- Keep fare guidance separated by complete journey type and route area.
-- Intercity samples must never be mixed with local journeys or another destination town.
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
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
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
    s.n,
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
$function$;

REVOKE ALL ON FUNCTION public.customer_get_fair_fare_guide_v2(text,text,text,text,text,text,text,text,text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.customer_get_fair_fare_guide_v2(text,text,text,text,text,text,text,text,text) FROM anon;
GRANT EXECUTE ON FUNCTION public.customer_get_fair_fare_guide_v2(text,text,text,text,text,text,text,text,text) TO authenticated;
