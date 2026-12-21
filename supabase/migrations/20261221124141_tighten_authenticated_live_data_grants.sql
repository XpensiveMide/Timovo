revoke all privileges on table public.driver_locations from authenticated;
grant select, insert, update, delete on table public.driver_locations to authenticated;

revoke all privileges on table public.notifications from authenticated;
grant select, update on table public.notifications to authenticated;

revoke all privileges on table public.trip_messages from authenticated;
grant select, insert on table public.trip_messages to authenticated;
