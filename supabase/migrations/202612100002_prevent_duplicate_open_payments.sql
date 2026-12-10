-- Prevent concurrent open Paystack checkouts for the same booking.
-- Failed/cancelled/succeeded attempts do not block a later legitimate payment attempt.
-- This migration is for review and staging first; do not apply directly to production.

begin;

-- Supports payer-scoped payment history reads and the payer foreign-key lookup.
create index if not exists trip_payment_attempts_payer_id_idx
  on public.trip_payment_attempts (payer_id);

create unique index if not exists trip_payment_attempts_one_open_paystack_per_booking
  on public.trip_payment_attempts (booking_id, provider)
  where provider = 'paystack'
    and status in ('created', 'pending');

comment on index public.trip_payment_attempts_one_open_paystack_per_booking is
  'Allows at most one created or pending Paystack payment attempt per booking.';

commit;
