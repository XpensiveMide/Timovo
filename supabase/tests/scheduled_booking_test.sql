-- Passenger creation: immediate and valid scheduled windows pass.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','99999999-9999-4999-8999-999999999999',true);
insert into public.bookings(id,customer_id,state,city,vehicle_type,scheduled_at)
values
 ('10000000-0000-4000-8000-000000000001','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',null),
 ('10000000-0000-4000-8000-000000000002','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '1 hour'),
 ('10000000-0000-4000-8000-999999999999','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '30 days');
commit;

-- Reject scheduled pickup less than one hour away.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','99999999-9999-4999-8999-999999999999',true);
do $$ begin
  begin
    insert into public.bookings(id,customer_id,state,city,vehicle_type,scheduled_at)
    values ('10000000-0000-4000-8000-000000000004','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '59 minutes');
    raise exception 'under-one-hour booking unexpectedly succeeded';
  exception when others then
    if sqlerrm='under-one-hour booking unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Choose a pickup time at least one hour%' then raise; end if;
  end;
  begin
    insert into public.bookings(id,customer_id,state,city,vehicle_type,scheduled_at)
    values ('10000000-0000-4000-8000-000000000005','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '31 days');
    raise exception 'over-30-day booking unexpectedly succeeded';
  exception when others then
    if sqlerrm='over-30-day booking unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Choose a pickup time at least one hour%' then raise; end if;
  end;
  begin
    insert into public.bookings(id,customer_id,state,city,vehicle_type,scheduled_at)
    values ('10000000-0000-4000-8000-000000000006','99999999-9999-4999-8999-999999999999','Ekiti','Inactive Town','car',now()+interval '2 hours');
    raise exception 'inactive-city booking unexpectedly succeeded';
  exception when others then
    if sqlerrm='inactive-city booking unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'This city is not currently available%' then raise; end if;
  end;
end $$;
commit;

-- RLS hides a scheduled booking outside the dispatch window and reveals it
-- at the 30-minute boundary to an approved, available local driver.
-- Seed pre-existing bookings whose pickup times have now entered dispatch.
alter table public.bookings disable trigger fixture_validate_new_booking;
insert into public.bookings(id,customer_id,state,city,vehicle_type,scheduled_at)
values
 ('20000000-0000-4000-8000-000000000001','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '31 minutes'),
 ('20000000-0000-4000-8000-000000000002','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '30 minutes');
alter table public.bookings enable trigger fixture_validate_new_booking;

begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ declare n integer; begin
  select count(*) into n from public.bookings where id='20000000-0000-4000-8000-000000000001';
  if n<>0 then raise exception 'driver could read scheduled booking before dispatch window'; end if;
  select count(*) into n from public.bookings where id='20000000-0000-4000-8000-000000000002';
  if n<>1 then raise exception 'eligible driver could not read booking at 30-minute boundary'; end if;
end $$;
commit;

-- Offers are blocked before the dispatch window, after pickup, with an
-- unlicensed driver, an unapproved vehicle, missing/expired documents,
-- mismatched vehicle class, or another driver's vehicle.
-- Seed pre-existing pending bookings at/around dispatch time. New passenger
-- bookings are separately tested against the one-hour minimum above.
alter table public.bookings disable trigger fixture_validate_new_booking;
insert into public.bookings(id,customer_id,state,city,vehicle_type,scheduled_at) values
 ('30000000-0000-4000-8000-000000000001','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '31 minutes'),
 ('30000000-0000-4000-8000-000000000002','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()-interval '1 minute'),
 ('30000000-0000-4000-8000-000000000003','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '30 minutes'),
 ('30000000-0000-4000-8000-000000000004','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '30 minutes'),
 ('30000000-0000-4000-8000-000000000005','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '30 minutes'),
 ('30000000-0000-4000-8000-000000000006','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '30 minutes'),
 ('30000000-0000-4000-8000-000000000007','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '30 minutes'),
 ('30000000-0000-4000-8000-000000000008','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','car',now()+interval '30 minutes'),
 ('30000000-0000-4000-8000-000000000009','99999999-9999-4999-8999-999999999999','Ekiti','Igbara-Odo','helicopter',now()+interval '30 minutes');
alter table public.bookings enable trigger fixture_validate_new_booking;

begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ begin
  begin
    insert into public.driver_offers values ('40000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001','11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',1500,'pending');
    raise exception 'early offer unexpectedly succeeded';
  exception when others then
    if sqlerrm='early offer unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Scheduled requests become available%' then raise; end if;
  end;
  begin
    insert into public.driver_offers values ('40000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000002','11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',1500,'pending');
    raise exception 'expired offer unexpectedly succeeded';
  exception when others then
    if sqlerrm='expired offer unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'The scheduled pickup time has passed%' then raise; end if;
  end;
  update public.drivers set licence_current=false where id='11111111-1111-4111-8111-111111111111';
  begin
    insert into public.driver_offers values ('40000000-0000-4000-8000-000000000003','30000000-0000-4000-8000-000000000003','11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',1500,'pending');
    raise exception 'unlicensed driver offer unexpectedly succeeded';
  exception when others then
    if sqlerrm='unlicensed driver offer unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'You are not eligible to offer%' then raise; end if;
  end;
  update public.drivers set licence_current=true where id='11111111-1111-4111-8111-111111111111';
  update public.vehicles set documents_current=false where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  begin
    insert into public.driver_offers values ('40000000-0000-4000-8000-000000000004','30000000-0000-4000-8000-000000000004','11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',1500,'pending');
    raise exception 'vehicle with expired/missing docs unexpectedly offered';
  exception when others then
    if sqlerrm='vehicle with expired/missing docs unexpectedly offered' then raise; end if;
    if sqlerrm not like 'Select your own approved vehicle%' then raise; end if;
  end;
  update public.vehicles set documents_current=true,verification_status='pending' where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  begin
    insert into public.driver_offers values ('40000000-0000-4000-8000-000000000005','30000000-0000-4000-8000-000000000005','11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',1500,'pending');
    raise exception 'pending vehicle offer unexpectedly succeeded';
  exception when others then
    if sqlerrm='pending vehicle offer unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Select your own approved vehicle%' then raise; end if;
  end;
  update public.vehicles set verification_status='approved' where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  begin
    insert into public.driver_offers values ('40000000-0000-4000-8000-000000000006','30000000-0000-4000-8000-000000000006','11111111-1111-4111-8111-111111111111','cccccccc-cccc-4ccc-8ccc-cccccccccccc',1500,'pending');
    raise exception 'vehicle class mismatch unexpectedly succeeded';
  exception when others then
    if sqlerrm='vehicle class mismatch unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Select your own approved vehicle%' then raise; end if;
  end;
  begin
    insert into public.driver_offers values ('40000000-0000-4000-8000-000000000007','30000000-0000-4000-8000-000000000007','11111111-1111-4111-8111-111111111111','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',1500,'pending');
    raise exception 'another driver vehicle unexpectedly succeeded';
  exception when others then
    if sqlerrm='another driver vehicle unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Select your own approved vehicle%' then raise; end if;
  end;
  update public.drivers set is_available=false where id='11111111-1111-4111-8111-111111111111';
  begin
    insert into public.driver_offers values ('40000000-0000-4000-8000-000000000008','30000000-0000-4000-8000-000000000008','11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',1500,'pending');
    raise exception 'offline driver offer unexpectedly succeeded';
  exception when others then
    if sqlerrm='offline driver offer unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'You are not eligible to offer%' then raise; end if;
  end;
  update public.drivers set is_available=true where id='11111111-1111-4111-8111-111111111111';
  begin
    insert into public.driver_offers values ('40000000-0000-4000-8000-000000000009','30000000-0000-4000-8000-000000000009','11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',1500,'pending');
    raise exception 'unknown vehicle class unexpectedly succeeded';
  exception when others then
    if sqlerrm='unknown vehicle class unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Select your own approved vehicle%' then raise; end if;
  end;
end $$;
commit;

-- At the 30-minute boundary, two eligible drivers can submit competing offers.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
insert into public.driver_offers values
 ('50000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000003','11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',1800,'pending');
commit;
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',true);
insert into public.driver_offers values
 ('50000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000003','22222222-2222-4222-8222-222222222222','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',1900,'pending');
commit;

begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','99999999-9999-4999-8999-999999999999',true);
select public.customer_accept_driver_offer('50000000-0000-4000-8000-000000000001');
commit;

do $$ begin
  if not exists (select 1 from public.bookings where id='30000000-0000-4000-8000-000000000003' and status='accepted' and driver_id='11111111-1111-4111-8111-111111111111' and vehicle_id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and agreed_fare=1800) then
    raise exception 'passenger acceptance did not bind the selected driver and vehicle';
  end if;
  if (select is_available from public.drivers where id='11111111-1111-4111-8111-111111111111') is distinct from false then
    raise exception 'accepted driver was not taken offline';
  end if;
  if (select status from public.driver_offers where id='50000000-0000-4000-8000-000000000001') <> 'accepted' then
    raise exception 'winning offer was not marked accepted';
  end if;
  if (select status from public.driver_offers where id='50000000-0000-4000-8000-000000000002') <> 'rejected' then
    raise exception 'competing offer was not rejected';
  end if;
end $$;

-- A second passenger acceptance attempt cannot win after the booking is accepted.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','99999999-9999-4999-8999-999999999999',true);
do $$ begin
  begin
    perform public.customer_accept_driver_offer('50000000-0000-4000-8000-000000000002');
    raise exception 'second acceptance unexpectedly succeeded';
  exception when others then
    if sqlerrm='second acceptance unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'You cannot accept an offer%' then raise; end if;
  end;
end $$;
commit;

select 'scheduled booking fixture tests passed' as result;
