-- Keep all negotiated NGN fare values within the precision supported by bookings.agreed_fare (numeric(12,2)).
-- The upper bound also rejects PostgreSQL numeric NaN and positive infinity.
ALTER TABLE public.driver_offers
  ADD CONSTRAINT driver_offers_offered_fare_upper_bound
  CHECK (offered_fare <= 9999999999.99),
  ADD CONSTRAINT driver_offers_passenger_counter_upper_bound
  CHECK (passenger_counter_fare IS NULL OR passenger_counter_fare <= 9999999999.99),
  ADD CONSTRAINT driver_offers_driver_counter_upper_bound
  CHECK (driver_counter_fare IS NULL OR driver_counter_fare <= 9999999999.99);

ALTER TABLE public.driver_offer_private_terms
  ADD CONSTRAINT driver_offer_private_terms_minimum_upper_bound
  CHECK (minimum_fare <= 9999999999.99);

ALTER TABLE public.bookings
  ADD CONSTRAINT bookings_agreed_fare_upper_bound
  CHECK (agreed_fare IS NULL OR agreed_fare <= 9999999999.99);
