-- A booking may receive at most one base trip-earned rewards entry.
-- This database invariant prevents duplicate awards even if a trusted worker retries
-- with a different idempotency key. Promotional/admin entries remain separate.
create unique index if not exists passenger_rewards_one_trip_award_per_booking
  on public.passenger_rewards_ledger (booking_id)
  where entry_type = 'trip_earned' and booking_id is not null;
