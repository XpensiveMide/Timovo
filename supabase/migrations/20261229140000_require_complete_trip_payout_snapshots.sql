-- Make trip-earnings transfer snapshots complete and arithmetically self-consistent.
-- This is a database boundary: malformed payout rows must fail closed even if
-- they are written outside the normal admin preparation function.
ALTER TABLE public.driver_payout_transfers
  DROP CONSTRAINT IF EXISTS driver_payout_transfers_trip_earnings_snapshot_check;

ALTER TABLE public.driver_payout_transfers
  ADD CONSTRAINT driver_payout_transfers_trip_earnings_snapshot_check
  CHECK (
    purpose <> 'trip_earnings'
    OR (
      compensation_id IS NULL
      AND booking_id IS NOT NULL
      AND payment_attempt_id IS NOT NULL
      AND fare_quote_id IS NOT NULL
      AND gross_fare IS NOT NULL
      AND gross_fare > 0
      AND platform_fee IS NOT NULL
      AND platform_fee >= 0
      AND platform_fee <= gross_fare
      AND driver_net IS NOT NULL
      AND driver_net > 0
      AND commission_rate IS NOT NULL
      AND commission_rate >= 0
      AND commission_rate <= 0.25
      AND platform_fee = round(gross_fare * commission_rate, 2)
      AND gross_fare = platform_fee + driver_net
      AND amount_kobo = round(driver_net * 100)::bigint
    )
  );
