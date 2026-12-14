-- Require complete, distinct destination-area data for every intercity booking.
-- Existing local bookings and historical records remain unchanged.
ALTER TABLE public.bookings
  ADD CONSTRAINT bookings_intercity_destination_required
  CHECK (
    journey_type <> 'intercity'
    OR (
      NULLIF(BTRIM(destination_city), '') IS NOT NULL
      AND NULLIF(BTRIM(destination_state), '') IS NOT NULL
      AND NOT (
        LOWER(BTRIM(city)) = LOWER(BTRIM(destination_city))
        AND LOWER(BTRIM(COALESCE(state, ''))) = LOWER(BTRIM(destination_state))
      )
    )
  ) NOT VALID;

ALTER TABLE public.bookings
  VALIDATE CONSTRAINT bookings_intercity_destination_required;
