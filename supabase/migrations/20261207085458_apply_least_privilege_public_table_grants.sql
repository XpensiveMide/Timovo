-- Remove the default broad API grants and re-enable only operations used by TIMOVO.
revoke all privileges on all tables in schema public from anon;
revoke all privileges on all tables in schema public from authenticated;

grant select on all tables in schema public to authenticated;
grant select on public.service_cities to anon;

grant update on public.profiles to authenticated;
grant insert on public.bookings to authenticated;
grant insert on public.drivers to authenticated;
grant insert on public.driver_offers to authenticated;
grant insert on public.vehicles to authenticated;

