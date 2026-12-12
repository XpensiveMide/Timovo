-- Tests for eligibility, freshness, privacy filtering and input bounds.
insert into public.driver_presence(driver_id,latitude,longitude,updated_at) values
 ('10000000-0000-4000-8000-000000000002',7.5000,4.9000,now()),
 ('10000000-0000-4000-8000-000000000003',7.5001,4.9001,now()),
 ('10000000-0000-4000-8000-000000000004',7.5002,4.9002,now()),
 ('10000000-0000-4000-8000-000000000005',7.5003,4.9003,now()),
 ('10000000-0000-4000-8000-000000000006',7.5004,4.9004,now()),
 ('10000000-0000-4000-8000-000000000007',7.5005,4.9005,now()),
 ('10000000-0000-4000-8000-000000000009',7.5006,4.9006,now());

-- The trigger must replace a forged client timestamp with server time.
do $timestamp_guard$
declare actual timestamptz;
begin
 select updated_at into actual from public.driver_presence
  where driver_id='10000000-0000-4000-8000-000000000002';
 if actual < now() - interval '5 seconds' then
   raise exception 'Presence trigger trusted a stale client timestamp';
 end if;
end
$timestamp_guard$;

-- Simulate a previously stored stale location after confirming that client
-- supplied timestamps cannot forge freshness. The trigger is disabled only
-- for this controlled fixture update.
alter table public.driver_presence disable trigger driver_presence_set_updated_at;
update public.driver_presence
   set updated_at=now() - interval '2 minutes'
 where driver_id='10000000-0000-4000-8000-000000000006';
alter table public.driver_presence enable trigger driver_presence_set_updated_at;

set role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',false);

do $presence_table_isolation$
declare n integer;
begin
 select count(*) into n from public.driver_presence;
 if n <> 0 then
   raise exception 'Passenger can directly read another driver location';
 end if;

 perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',false);
 select count(*) into n from public.driver_presence;
 if n <> 1 then
   raise exception 'Driver cannot read their own presence row';
 end if;

 perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',false);
end
$presence_table_isolation$;

do $eligible_driver_only$
declare n integer; row_data record;
begin
 select count(*) into n
 from public.customer_find_nearby_drivers(7.5,4.9,5000,null,null);
 if n <> 1 then
   raise exception 'Expected exactly one eligible nearby driver, got %',n;
 end if;
 select * into row_data
 from public.customer_find_nearby_drivers(7.5,4.9,5000,'Ekiti','Igbara-Odo');
 if row_data.driver_name <> 'Driver Approved'
    or row_data.vehicle_color <> 'Black'
    or row_data.vehicle_make <> 'Toyota' then
   raise exception 'Approved driver summary did not match expected safe public fields';
 end if;
 if row_data.distance_m < 0 then
   raise exception 'Distance must not be negative';
 end if;
end
$eligible_driver_only$;

do $filters_and_bounds$
declare n integer;
begin
 select count(*) into n from public.customer_find_nearby_drivers(7.5,4.9,499,null,null);
 if n <> 0 then raise exception 'Out-of-range radius must return no drivers'; end if;
 select count(*) into n from public.customer_find_nearby_drivers(7.5,4.9,5000,'Ekiti','Wrong Town');
 if n <> 0 then raise exception 'City filter must be respected'; end if;
 select count(*) into n from public.customer_find_nearby_drivers(7.5,4.9,5000,'Wrong State',null);
 if n <> 0 then raise exception 'State filter must be respected'; end if;
end
$filters_and_bounds$;

select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000008',false);
do $non_passenger_denied$
declare n integer;
begin
 select count(*) into n from public.customer_find_nearby_drivers(7.5,4.9,5000,null,null);
 if n <> 0 then raise exception 'Non-passenger account received driver discovery results'; end if;
end
$non_passenger_denied$;

reset role;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',false);
do $fair_fare_fails_closed$
declare guide record;
begin
 select * into guide
 from public.customer_get_fair_fare_guide(
   'Igbara-Odo Market','FUTA Gate','Igbara-Odo','Ekiti','ride','car'
 );
 if guide.available is distinct from false
    or guide.sample_count <> 0
    or guide.lower_fare is not null
    or guide.typical_fare is not null
    or guide.upper_fare is not null then
   raise exception 'Fair fare guide must not invent a range without comparable completed trips';
 end if;
end
$fair_fare_fails_closed$;

-- Nine comparable trips are insufficient; the tenth unlocks a data-backed
-- interquartile range and median. An old trip outside the 90-day window is ignored.
insert into public.bookings(id,status,agreed_fare,trip_completed_at,pickup,destination,city,state,service_type,vehicle_type)
select md5('timovo-fare-fixture-'||g)::uuid,
       'completed',
       g * 1000,
       now() - interval '10 days',
       case when g=1 then 'Igbara-Odo  Market' else 'Igbara-Odo Market' end,
       'FUTA Gate','Igbara-Odo','Ekiti','ride','car'
from generate_series(1,9) g;

do $fair_fare_nine_samples$
declare guide record;
begin
 select * into guide from public.customer_get_fair_fare_guide(
   'Igbara-Odo Market','FUTA Gate','Igbara-Odo','Ekiti','ride','car'
 );
 if guide.available is distinct from false or guide.sample_count <> 9
    or guide.lower_fare is not null or guide.typical_fare is not null
    or guide.upper_fare is not null then
   raise exception 'Nine comparable trips must not unlock a fare estimate';
 end if;
end
$fair_fare_nine_samples$;

insert into public.bookings(id,status,agreed_fare,trip_completed_at,pickup,destination,city,state,service_type,vehicle_type)
values ('40000000-0000-4000-8000-000000000010','completed',10000,now()-interval '10 days',
        'Igbara-Odo Market','FUTA Gate','Igbara-Odo','Ekiti','ride','car');

insert into public.bookings(id,status,agreed_fare,trip_completed_at,pickup,destination,city,state,service_type,vehicle_type)
values ('40000000-0000-4000-8000-000000000011','completed',999999,now()-interval '120 days',
        'Igbara-Odo Market','FUTA Gate','Igbara-Odo','Ekiti','ride','car');

do $fair_fare_ten_samples$
declare guide record;
begin
 select * into guide from public.customer_get_fair_fare_guide(
   'Igbara-Odo Market','FUTA Gate','Igbara-Odo','Ekiti','ride','car'
 );
 if guide.available is distinct from true or guide.sample_count <> 10 then
   raise exception 'Ten recent comparable trips should unlock fare guidance';
 end if;
 if guide.lower_fare <> 3250 or guide.typical_fare <> 5500 or guide.upper_fare <> 7750 then
   raise exception 'Unexpected interquartile fare range or median: %, %, %',
     guide.lower_fare,guide.typical_fare,guide.upper_fare;
 end if;
end
$fair_fare_ten_samples$;

set role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000008',false);
do $fair_fare_non_customer_denied$
declare guide record;
begin
 select * into guide from public.customer_get_fair_fare_guide(
   'Igbara-Odo Market','FUTA Gate','Igbara-Odo','Ekiti','ride','car'
 );
 if found then
   raise exception 'Non-passenger account received fair fare guidance';
 end if;
end
$fair_fare_non_customer_denied$;
reset role;

select 'PASS: nearby discovery and fair-fare safeguards' as test_result;
