-- Seed nineteen active/recent links for the passenger. Two different bookings
-- remain available for concurrent requests, so only one can become link 20.
INSERT INTO private.timovo_trip_share_tokens(booking_id,customer_id,token_hash,expires_at)
SELECT
  md5('timovo-trip-share-booking-'||g)::uuid,
  '11111111-1111-4111-8111-111111111111',
  extensions.digest('timovo-trip-share-seed-'||g,'sha256'),
  now()+interval '1 hour'
FROM generate_series(1,19) g;
