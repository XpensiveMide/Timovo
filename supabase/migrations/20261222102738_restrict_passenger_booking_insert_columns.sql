REVOKE INSERT ON TABLE public.bookings FROM authenticated;
GRANT INSERT (
  customer_id,
  service_type,
  pickup,
  destination,
  city,
  state,
  vehicle_type,
  customer_offer,
  currency,
  scheduled_at,
  pickup_latitude,
  pickup_longitude,
  journey_type,
  destination_city,
  destination_state,
  destination_latitude,
  destination_longitude
) ON TABLE public.bookings TO authenticated;