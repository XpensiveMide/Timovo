-- Remove the exposed public schema from SECURITY DEFINER RPC search paths.
-- All application objects referenced by these functions are schema-qualified;
-- PostgreSQL continues to resolve built-ins through pg_catalog.
ALTER FUNCTION public.customer_find_nearby_drivers(
  double precision, double precision, integer, text, text, text
) SET search_path = '';

ALTER FUNCTION public.customer_get_fair_fare_guide(
  text, text, text, text, text, text
) SET search_path = '';

ALTER FUNCTION public.customer_get_fair_fare_guide_v2(
  text, text, text, text, text, text, text, text, text
) SET search_path = '';
