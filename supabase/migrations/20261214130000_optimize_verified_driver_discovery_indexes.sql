CREATE INDEX IF NOT EXISTS drivers_available_service_area_idx
ON public.drivers (lower(operating_state), lower(operating_city), id)
WHERE verification_status = 'approved' AND is_available = true;

CREATE INDEX IF NOT EXISTS service_cities_active_lookup_idx
ON public.service_cities (lower(state), lower(city))
WHERE is_active = true AND country = 'Nigeria';

CREATE INDEX IF NOT EXISTS vehicles_approved_driver_category_idx
ON public.vehicles (driver_id, vehicle_type, verified_at DESC NULLS LAST, created_at DESC)
INCLUDE (make, model, color)
WHERE verification_status = 'approved';
