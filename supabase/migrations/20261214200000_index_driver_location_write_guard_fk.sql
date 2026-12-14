-- Index the driver foreign key used by the private live-location write guard.
-- The primary key begins with booking_id, so it does not cover driver_id lookups.
create index if not exists timovo_driver_location_write_guard_driver_id_idx
  on private.timovo_driver_location_write_guard (driver_id);
