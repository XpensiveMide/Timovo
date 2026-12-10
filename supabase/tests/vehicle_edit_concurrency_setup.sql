-- Two-session vehicle edit serialization fixture. Run after vehicle_edit_rpc_test.sql.
update public.bookings set status='completed'
where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
update public.drivers set is_available=true
where id='11111111-1111-4111-8111-111111111111';

-- Hold the first transaction inside its UPDATE after the RPC has acquired
-- driver -> vehicle locks, ensuring the second connection overlaps and waits.
create or replace function public.fixture_delay_vehicle_edit()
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
create trigger aaa_fixture_delay_vehicle_edit
before update on public.vehicles
for each row execute function public.fixture_delay_vehicle_edit();
