-- Two-session race fixture. Run after scheduled_booking_test.sql.
-- Seed a fresh booking and two eligible offers while bypassing only fixture triggers.
update public.drivers set is_available=true
where id in ('11111111-1111-4111-8111-111111111111','22222222-2222-4222-8222-222222222222');

alter table public.bookings disable trigger fixture_validate_new_booking;
insert into public.bookings(id,customer_id,state,city,vehicle_type,scheduled_at)
values ('60000000-0000-4000-8000-000000000001',
        '99999999-9999-4999-8999-999999999999',
        'Ekiti','Igbara-Odo','car',now()+interval '5 minutes');
alter table public.bookings enable trigger fixture_validate_new_booking;

alter table public.driver_offers disable trigger fixture_validate_driver_offer;
insert into public.driver_offers(id,booking_id,driver_id,vehicle_id,offered_fare,status) values
 ('70000000-0000-4000-8000-000000000001','60000000-0000-4000-8000-000000000001',
  '11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',1800,'pending'),
 ('70000000-0000-4000-8000-000000000002','60000000-0000-4000-8000-000000000001',
  '22222222-2222-4222-8222-222222222222','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',1900,'pending');
alter table public.driver_offers enable trigger fixture_validate_driver_offer;

-- Keep the winning transaction holding the booking row long enough for the
-- second independent connection to block on SELECT ... FOR UPDATE.
create or replace function public.fixture_delay_acceptance()
returns trigger language plpgsql as $$
begin
  if new.id='60000000-0000-4000-8000-000000000001'
     and new.status='accepted' and old.status='pending' then
    perform pg_sleep(1.5);
  end if;
  return new;
end $$;
create trigger fixture_delay_acceptance
before update on public.bookings
for each row execute function public.fixture_delay_acceptance();
