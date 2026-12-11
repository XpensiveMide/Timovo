-- Acceptance-versus-vehicle-edit concurrency fixture.
-- Run after scheduled_booking_test.sql and migration 202612100015.
alter table public.vehicles
  add column if not exists color text,
  add column if not exists make text,
  add column if not exists model text,
  add column if not exists plate_number text;

create or replace function public.fixture_guard_vehicle_identity()
returns trigger language plpgsql security definer set search_path=pg_catalog
as $$
begin
  if new.color is distinct from old.color
    or new.make is distinct from old.make
    or new.model is distinct from old.model
    or new.plate_number is distinct from old.plate_number then
    new.verification_status := 'pending';
    update public.drivers set is_available=false where id=old.driver_id;
  end if;
  return new;
end $$;
update public.bookings set status='completed'
where status in ('accepted','arrived','in_progress')
  and (driver_id='11111111-1111-4111-8111-111111111111'
       or vehicle_id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
update public.vehicles set verification_status='approved',documents_current=true,
  color='White',make='Toyota',model='Corolla',plate_number='OLD-123'
where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

create trigger fixture_guard_vehicle_identity
before update on public.vehicles
for each row execute function public.fixture_guard_vehicle_identity();

update public.drivers set is_available=true
where id='11111111-1111-4111-8111-111111111111';

alter table public.bookings disable trigger fixture_validate_new_booking;
insert into public.bookings(id,customer_id,state,city,vehicle_type,scheduled_at,status)
values ('61000000-0000-4000-8000-000000000001',
        '99999999-9999-4999-8999-999999999999',
        'Ekiti','Igbara-Odo','car',now()+interval '5 minutes','pending');
alter table public.bookings enable trigger fixture_validate_new_booking;

alter table public.driver_offers disable trigger fixture_validate_driver_offer;
insert into public.driver_offers(id,booking_id,driver_id,vehicle_id,offered_fare,status)
values ('71000000-0000-4000-8000-000000000001',
        '61000000-0000-4000-8000-000000000001',
        '11111111-1111-4111-8111-111111111111',
        'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',2000,'pending');
alter table public.driver_offers enable trigger fixture_validate_driver_offer;

-- Delay the identity-changing UPDATE while the edit RPC holds driver/vehicle
-- locks. The acceptance session overlaps and must recheck after that lock.
create or replace function public.fixture_delay_vehicle_identity_edit()
returns trigger language plpgsql as $$
begin
  if new.color is distinct from old.color
    or new.make is distinct from old.make
    or new.model is distinct from old.model
    or new.plate_number is distinct from old.plate_number then
    perform pg_sleep(1.5);
  end if;
  return new;
end $$;
create trigger aaa_fixture_delay_vehicle_identity_edit
before update on public.vehicles
for each row execute function public.fixture_delay_vehicle_identity_edit();
