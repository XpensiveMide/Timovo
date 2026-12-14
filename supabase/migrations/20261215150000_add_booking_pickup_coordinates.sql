alter table public.bookings
  add column if not exists pickup_latitude double precision,
  add column if not exists pickup_longitude double precision;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.bookings'::regclass
      and conname = 'bookings_pickup_coordinates_valid'
  ) then
    alter table public.bookings
      add constraint bookings_pickup_coordinates_valid
      check (
        (pickup_latitude is null and pickup_longitude is null)
        or (
          pickup_latitude between -90 and 90
          and pickup_longitude between -180 and 180
        )
      );
  end if;
end $$;

create index if not exists bookings_pending_pickup_coordinates_idx
  on public.bookings (state, city, status)
  where status = 'pending' and pickup_latitude is not null and pickup_longitude is not null;
