create unique index if not exists trip_payment_attempts_one_open_paystack_per_booking
on public.trip_payment_attempts (booking_id, provider)
where provider = 'paystack' and status in ('created', 'pending');