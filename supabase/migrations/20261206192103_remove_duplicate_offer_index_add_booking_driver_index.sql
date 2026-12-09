drop index if exists public.driver_offers_one_per_driver_booking_uidx;
create index if not exists bookings_driver_id_idx on public.bookings (driver_id);
