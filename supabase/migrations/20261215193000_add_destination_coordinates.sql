alter table public.bookings
  add column if not exists destination_latitude double precision,
  add column if not exists destination_longitude double precision;

alter table public.bookings
  drop constraint if exists bookings_destination_coordinates_valid;

alter table public.bookings
  add constraint bookings_destination_coordinates_valid
  check (
    (destination_latitude is null and destination_longitude is null)
    or (
      destination_latitude between -90 and 90
      and destination_longitude between -180 and 180
    )
  );
