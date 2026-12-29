\set ON_ERROR_STOP on
insert into public.drivers(id,verification_status,is_available,operating_state,operating_city,vehicle_arrangement)
 values ('11111111-1111-4111-8111-111111111111','approved',false,'Ekiti','Ado-Ekiti','own_vehicle');
insert into public.vehicles values
 ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','approved');
insert into public.service_cities values('Ekiti','Ado-Ekiti','Nigeria',true);
insert into public.driver_verification_documents values
 ('12121212-1212-4212-8212-121212121212','11111111-1111-4111-8111-111111111111','drivers_license','approved',(now() at time zone 'Africa/Lagos')::date+90,now());
insert into public.vehicle_verification_documents values
 ('13131313-1313-4313-8313-131313131313','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','vehicle_registration','approved',null,now()),
 ('14141414-1414-4414-8414-141414141414','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','insurance','approved',(now() at time zone 'Africa/Lagos')::date+90,now());

-- Valid driver and current documents can go online.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.driver_set_availability(true);
commit;
do $$ begin
 if not (select is_available from public.drivers where id='11111111-1111-4111-8111-111111111111') then raise exception 'valid driver could not go online'; end if;
end $$;

-- A revoked TIMOVO session cannot change availability.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select set_config('request.jwt.claim.timovo_session_active','false',true);
do $do$ begin
 begin perform public.driver_set_availability(false); raise exception 'revoked session unexpectedly changed availability';
 exception when others then if sqlerrm='revoked session unexpectedly changed availability' then raise; end if; end;
end $do$;
commit;

-- Administrator identities cannot use driver availability controls.
insert into public.admin_users values('11111111-1111-4111-8111-111111111111');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $do$ begin
 begin perform public.driver_set_availability(false); raise exception 'admin unexpectedly changed driver availability';
 exception when others then if sqlerrm='admin unexpectedly changed driver availability' then raise; end if; end;
end $do$;
commit;
delete from public.admin_users where user_id='11111111-1111-4111-8111-111111111111';

-- Null availability must never silently bypass online checks.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ begin
 begin perform public.driver_set_availability(null); raise exception 'null availability unexpectedly succeeded';
 exception when others then if sqlerrm <> 'Availability must be true or false.' then raise; end if; end;
end $$;
commit;

-- Expired latest licence fails closed.
insert into public.driver_verification_documents values
 ('15151515-1515-4515-8515-151515151515','11111111-1111-4111-8111-111111111111','drivers_license','approved',(now() at time zone 'Africa/Lagos')::date-1,now()+interval '1 second');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ begin
 begin perform public.driver_set_availability(true); raise exception 'expired licence unexpectedly allowed online'; 
 exception when others then if sqlerrm='expired licence unexpectedly allowed online' then raise; end if; end;
end $$;
commit;

-- Going offline remains available even when documents have expired and clears stale presence.
insert into public.driver_presence(driver_id,latitude,longitude) values('11111111-1111-4111-8111-111111111111',7.6,5.2);
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.driver_set_availability(false);
commit;
do $do$ begin if exists(select 1 from public.driver_presence where driver_id='11111111-1111-4111-8111-111111111111') then raise exception 'going offline did not clear stale driver presence'; end if; end $do$;

-- Restore a current latest licence, then expired insurance fails closed.
insert into public.driver_verification_documents values
 ('16161616-1616-4616-8616-161616161616','11111111-1111-4111-8111-111111111111','drivers_license','approved',(now() at time zone 'Africa/Lagos')::date+90,now()+interval '2 seconds');
insert into public.vehicle_verification_documents values
 ('17171717-1717-4717-8717-171717171717','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','insurance','approved',(now() at time zone 'Africa/Lagos')::date-1,now()+interval '1 second');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ begin
 begin perform public.driver_set_availability(true); raise exception 'expired insurance unexpectedly allowed online';
 exception when others then if sqlerrm='expired insurance unexpectedly allowed online' then raise; end if; end;
end $$;
commit;

-- If roadworthiness is submitted, its latest version must be approved and current.
insert into public.vehicle_verification_documents values
 ('19191919-1919-4919-8919-191919191919','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','roadworthiness','approved',(now() at time zone 'Africa/Lagos')::date-1,now()+interval '3 seconds');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ begin
 begin perform public.driver_set_availability(true); raise exception 'expired roadworthiness unexpectedly allowed online';
 exception when others then if sqlerrm='expired roadworthiness unexpectedly allowed online' then raise; end if; end;
end $$;
commit;
delete from public.vehicle_verification_documents where id='19191919-1919-4919-8919-191919191919';

-- A newer pending vehicle-registration upload supersedes the older approval.
insert into public.vehicle_verification_documents values
 ('20202020-2020-4020-8020-202020202020','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','vehicle_registration','pending',null,now()+interval '4 seconds');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ begin
 begin perform public.driver_set_availability(true); raise exception 'superseded vehicle registration unexpectedly allowed online';
 exception when others then if sqlerrm='superseded vehicle registration unexpectedly allowed online' then raise; end if; end;
end $$;
commit;
delete from public.vehicle_verification_documents where id='20202020-2020-4020-8020-202020202020';

-- No active local service area or active trip can pass online activation.
delete from public.vehicle_verification_documents where id='17171717-1717-4717-8717-171717171717';
update public.service_cities set is_active=false;
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ begin
 begin perform public.driver_set_availability(true); raise exception 'inactive city unexpectedly allowed online';
 exception when others then if sqlerrm='inactive city unexpectedly allowed online' then raise; end if; end;
end $$;
commit;
update public.service_cities set is_active=true;
insert into public.bookings values('18181818-1818-4818-8818-181818181818','11111111-1111-4111-8111-111111111111','in_progress');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ begin
 begin perform public.driver_set_availability(true); raise exception 'driver with active trip unexpectedly went online';
 exception when others then if sqlerrm='driver with active trip unexpectedly went online' then raise; end if; end;
end $$;
commit;

-- Unauthenticated activation is denied.
do $$ begin
 begin perform public.driver_set_availability(true); raise exception 'unauthenticated activation unexpectedly succeeded';
 exception when others then if sqlerrm='unauthenticated activation unexpectedly succeeded' then raise; end if; end;
end $$;

delete from public.bookings where id='18181818-1818-4818-8818-181818181818';

-- Partner-owned vehicles require explicit owner permission and contact details.
update public.drivers set vehicle_arrangement='partner_vehicle' where id='11111111-1111-4111-8111-111111111111';
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $do$ begin
 begin perform public.driver_set_availability(true); raise exception 'partner vehicle without owner permission unexpectedly went online';
 exception when others then if sqlerrm='partner vehicle without owner permission unexpectedly went online' then raise; end if; end;
end $do$;
commit;
update public.drivers set partner_vehicle_permission=true,partner_vehicle_owner_name='Vehicle Owner',partner_vehicle_owner_phone='08000000000',vehicle_arrangement='own_vehicle' where id='11111111-1111-4111-8111-111111111111';

-- A rented or leased vehicle must identify its rental provider.
update public.drivers set vehicle_arrangement='rented_leased' where id='11111111-1111-4111-8111-111111111111';
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $do$ begin
 begin perform public.driver_set_availability(true); raise exception 'rented vehicle without provider unexpectedly went online';
 exception when others then if sqlerrm='rented vehicle without provider unexpectedly went online' then raise; end if; end;
end $do$;
commit;
update public.drivers set vehicle_arrangement='own_vehicle' where id='11111111-1111-4111-8111-111111111111';

select 'driver availability session, role, arrangement, document and dispatch gates passed' as result;


-- Review cannot approve an older vehicle document after a replacement exists.
insert into public.vehicle_verification_documents values
 ('21212121-2121-4121-8121-212121212121','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','insurance','pending',current_date+90,now()+interval '5 seconds'),
 ('22222222-2222-4222-8222-222222222222','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','insurance','pending',current_date+90,now()+interval '6 seconds');
do $$ begin
 begin
  update public.vehicle_verification_documents set review_status='approved'
  where id='21212121-2121-4121-8121-212121212121';
  raise exception 'superseded approval unexpectedly succeeded';
 exception when others then
  if sqlerrm not like 'A newer vehicle safety document exists%' then raise; end if;
 end;
end $$;
update public.vehicle_verification_documents set review_status='approved'
where id='22222222-2222-4222-8222-222222222222';
do $$ begin
 if (select review_status from public.vehicle_verification_documents where id='22222222-2222-4222-8222-222222222222') <> 'approved' then
  raise exception 'latest vehicle document could not be approved';
 end if;
end $$;
