CREATE INDEX IF NOT EXISTS bookings_customer_created_at_idx
  ON public.bookings (customer_id, created_at DESC);

CREATE INDEX IF NOT EXISTS bookings_city_status_created_at_idx
  ON public.bookings (city, status, created_at DESC);

CREATE INDEX IF NOT EXISTS driver_offers_booking_status_created_at_idx
  ON public.driver_offers (booking_id, status, created_at DESC);

CREATE INDEX IF NOT EXISTS driver_offers_driver_status_created_at_idx
  ON public.driver_offers (driver_id, status, created_at DESC);

CREATE INDEX IF NOT EXISTS trip_updates_booking_created_at_idx
  ON public.trip_updates (booking_id, created_at DESC);

CREATE INDEX IF NOT EXISTS vehicles_driver_created_at_idx
  ON public.vehicles (driver_id, created_at DESC);

