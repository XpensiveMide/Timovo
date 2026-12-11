-- Model the trigger bindings already present in the deployed TIMOVO schema.
create trigger fixture_validate_new_booking
before insert on public.bookings
for each row execute function public.validate_new_booking();

create trigger fixture_validate_driver_offer
before insert on public.driver_offers
for each row execute function public.validate_driver_offer();
