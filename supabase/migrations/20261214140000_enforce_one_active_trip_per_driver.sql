create unique index if not exists bookings_one_active_trip_per_driver_idx
on public.bookings (driver_id)
where driver_id is not null
  and status in ('accepted','arrived','in_progress');