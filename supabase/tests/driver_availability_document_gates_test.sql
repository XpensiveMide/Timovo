\set ON_ERROR_STOP on
insert into public.drivers(id,verification_status,is_available,operating_state,operating_city,vehicle_arrangement)
 values ('11111111-1111-4111-8111-111111111111','approved',false,'Ekiti','Ado-Ekiti','own_vehicle');
insert into public.vehicles(id,driver_id,verification_status,vehicle_type) values
 ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','approved','motorcycle');
insert into public.service_cities values('Ekiti','Ado-Ekiti','Nigeria',true);
insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('12121212-1212-4212-8212-121212121212','11111111-1111-4111-8111-111111111111','drivers_license','approved',(now() at time zone 'Africa/Lagos')::date+90,now());
insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('10101010-1010-4010-8010-101010101010','11111111-1111-4111-8111-111111111111','identity','approved',null,now());
insert into public.vehicle_verification_documents(id,vehicle_id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('13131313-1313-4313-8313-131313131313','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','vehicle_registration','approved',null,now()),
 ('14141414-1414-4414-8414-141414141414','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','insurance','approved',(now() at time zone 'Africa/Lagos')::date+90,now()),
 ('15151515-1515-4515-8515-151515151515','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','ekiti_vehicle_inspection','approved',(now() at time zone 'Africa/Lagos')::date+90,now());

-- Ekiti motorcycle dispatch is blocked until a current riding permit is approved.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $ekiti_permit_missing$ begin
 begin
  perform public.driver_set_availability(true);
  raise exception 'Ekiti motorcycle unexpectedly went online without a riding permit';
 exception when others then
  if sqlerrm='Ekiti motorcycle unexpectedly went online without a riding permit' then raise; end if;
  if sqlerrm not like 'Your identity, driver licence and any required state riding permit%' then raise; end if;
 end;
end $ekiti_permit_missing$;
commit;

insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('23232323-2323-4323-8323-232323232323','11111111-1111-4111-8111-111111111111','ekiti_riding_permit','approved',(now() at time zone 'Africa/Lagos')::date+90,now());

-- Valid Ekiti motorcycle driver with a current approved permit can go online.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.driver_set_availability(true);
commit;

-- A current approved Ekiti Vehicle Inspection Certificate is part of the vehicle gate.
do $ekiti_vio_current$ begin
 if not public.vehicle_has_current_documents('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') then
  raise exception 'Current approved Ekiti inspection certificate was not accepted';
 end if;
end $ekiti_vio_current$;

-- A newer pending inspection certificate supersedes the prior approval.
insert into public.vehicle_verification_documents(id,vehicle_id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('18181818-1818-4818-8818-181818181818','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','ekiti_vehicle_inspection','pending',(now() at time zone 'Africa/Lagos')::date+90,now()+interval '1 second');
do $ekiti_vio_pending$ begin
 if public.vehicle_has_current_documents('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') then
  raise exception 'Pending latest Ekiti inspection certificate unexpectedly passed';
 end if;
end $ekiti_vio_pending$;

-- A newer current approval restores the vehicle gate; an expired latest certificate blocks it.
insert into public.vehicle_verification_documents(id,vehicle_id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('19191919-1919-4919-8919-191919191919','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','ekiti_vehicle_inspection','approved',(now() at time zone 'Africa/Lagos')::date+90,now()+interval '2 seconds');
do $ekiti_vio_renewed$ begin
 if not public.vehicle_has_current_documents('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') then
  raise exception 'Renewed current Ekiti inspection certificate did not restore eligibility';
 end if;
end $ekiti_vio_renewed$;
insert into public.vehicle_verification_documents(id,vehicle_id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('20202020-2020-4020-8020-202020202020','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','ekiti_vehicle_inspection','approved',(now() at time zone 'Africa/Lagos')::date-1,now()+interval '3 seconds');
do $ekiti_vio_expired$ begin
 if public.vehicle_has_current_documents('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') then
  raise exception 'Expired latest Ekiti inspection certificate unexpectedly passed';
 end if;
end $ekiti_vio_expired$;

-- The Ekiti-specific inspection document is not imposed on a driver operating in another state.
update public.drivers set operating_state='Ondo' where id='11111111-1111-4111-8111-111111111111';
do $other_state_vio$ begin
 if not public.vehicle_has_current_documents('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') then
  raise exception 'Ekiti-only inspection gate incorrectly blocked a non-Ekiti vehicle';
 end if;
end $other_state_vio$;
update public.drivers set operating_state='Ekiti' where id='11111111-1111-4111-8111-111111111111';
delete from public.vehicle_verification_documents where id='20202020-2020-4020-8020-202020202020';

-- Administrator rejection of Ekiti inspection evidence takes the vehicle and driver offline.
insert into public.admin_users values('33333333-3333-4333-8333-333333333333');
insert into public.vehicle_verification_documents(id,vehicle_id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('21212121-2121-4121-8121-212121212121','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','ekiti_vehicle_inspection','pending',(now() at time zone 'Africa/Lagos')::date+90,now()+interval '4 seconds');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
select public.admin_review_vehicle_document('21212121-2121-4121-8121-212121212121','rejected','Inspection evidence could not be verified.');
commit;
do $ekiti_vio_rejected$ begin
 if (select verification_status from public.vehicles where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') <> 'pending' then
  raise exception 'Rejected Ekiti inspection evidence did not return vehicle to pending';
 end if;
 if (select is_available from public.drivers where id='11111111-1111-4111-8111-111111111111') then
  raise exception 'Rejected Ekiti inspection evidence did not take driver offline';
 end if;
end $ekiti_vio_rejected$;

-- A superseded Ekiti inspection submission cannot be approved by a direct row update.
insert into public.vehicle_verification_documents(id,vehicle_id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('17181818-1718-4718-8718-171818181818','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','ekiti_vehicle_inspection','pending',(now() at time zone 'Africa/Lagos')::date+90,now()-interval '1 second');
do $ekiti_vio_superseded$ begin
 begin
  update public.vehicle_verification_documents
  set review_status='approved'
  where id='17181818-1718-4718-8718-171818181818';
  raise exception 'Superseded Ekiti inspection evidence was approved';
 exception when others then
  if sqlerrm='Superseded Ekiti inspection evidence was approved' then raise; end if;
  if sqlerrm not like 'A newer vehicle safety document exists%' then raise; end if;
 end;
end $ekiti_vio_superseded$;

-- Restore the latest inspection approval after the deliberate rejection above.
update public.vehicle_verification_documents
set review_status='approved', valid_until=(now() at time zone 'Africa/Lagos')::date+90
where id='21212121-2121-4121-8121-212121212121';
update public.vehicles set verification_status='approved'
where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
do $$ begin
 if not public.vehicle_has_current_documents('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') then
  raise exception 'Restored inspection evidence did not restore vehicle eligibility';
 end if;
end $$;

-- A newer pending Ekiti permit supersedes the previous approval.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.driver_set_availability(false);
insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('24242424-2424-4424-8424-242424242424','11111111-1111-4111-8111-111111111111','ekiti_riding_permit','pending',(now() at time zone 'Africa/Lagos')::date+90,now()+interval '1 second');
do $pending_permit$ begin
 begin
  perform public.driver_set_availability(true);
  raise exception 'Pending Ekiti permit unexpectedly allowed online';
 exception when others then
  if sqlerrm='Pending Ekiti permit unexpectedly allowed online' then raise; end if;
 end;
end $pending_permit$;
commit;

-- A later current approved permit restores eligibility; an expired latest permit blocks it.
insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('25252525-2525-4525-8525-252525252525','11111111-1111-4111-8111-111111111111','ekiti_riding_permit','approved',(now() at time zone 'Africa/Lagos')::date+90,now()+interval '2 seconds');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.driver_set_availability(true);
select public.driver_set_availability(false);
commit;
insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('26262626-2626-4626-8626-262626262626','11111111-1111-4111-8111-111111111111','ekiti_riding_permit','approved',(now() at time zone 'Africa/Lagos')::date-1,now()+interval '3 seconds');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $expired_permit$ begin
 begin
  perform public.driver_set_availability(true);
  raise exception 'Expired Ekiti riding permit unexpectedly allowed online';
 exception when others then
  if sqlerrm='Expired Ekiti riding permit unexpectedly allowed online' then raise; end if;
  if sqlerrm not like 'Your identity, driver licence and any required state riding permit%' then raise; end if;
 end;
end $expired_permit$;
commit;

-- Car-only Ekiti drivers are not required to upload a motorcycle riding permit.
update public.vehicles set vehicle_type='car' where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
delete from public.driver_verification_documents where document_type='ekiti_riding_permit';
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.driver_set_availability(true);
commit;
update public.vehicles set vehicle_type='motorcycle' where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

-- Rejection of a new Ekiti riding permit forces an online driver offline.
insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('26272727-2627-4627-8627-262727272727','11111111-1111-4111-8111-111111111111','ekiti_riding_permit','approved',(now() at time zone 'Africa/Lagos')::date+90,now()+interval '4 seconds');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.driver_set_availability(true);
commit;
insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('27272727-2727-4727-8727-272727272727','11111111-1111-4111-8111-111111111111','ekiti_riding_permit','pending',(now() at time zone 'Africa/Lagos')::date+90,now()+interval '5 seconds');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
select public.admin_review_driver_document('27272727-2727-4727-8727-272727272727','rejected','Permit evidence could not be verified.');
commit;
do $rejected_permit$ begin
 if (select is_available from public.drivers where id='11111111-1111-4111-8111-111111111111') then
  raise exception 'Rejected Ekiti permit did not force the driver offline';
 end if;
 if (select verification_status from public.drivers where id='11111111-1111-4111-8111-111111111111') <> 'approved' then
  raise exception 'Rejecting a state riding permit unexpectedly revoked base driver identity approval';
 end if;
end $rejected_permit$;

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
insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until,submitted_at) values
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
insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('16161616-1616-4616-8616-161616161616','11111111-1111-4111-8111-111111111111','drivers_license','approved',(now() at time zone 'Africa/Lagos')::date+90,now()+interval '2 seconds');
insert into public.vehicle_verification_documents(id,vehicle_id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('17171717-1717-4717-8717-171717171717','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','insurance','approved',(now() at time zone 'Africa/Lagos')::date-1,now()+interval '1 second');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$ begin
 begin perform public.driver_set_availability(true); raise exception 'expired insurance unexpectedly allowed online';
 exception when others then if sqlerrm='expired insurance unexpectedly allowed online' then raise; end if; end;
end $$;
commit;

-- If roadworthiness is submitted, its latest version must be approved and current.
insert into public.vehicle_verification_documents(id,vehicle_id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('43434343-4343-4343-8343-434343434343','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','roadworthiness','approved',(now() at time zone 'Africa/Lagos')::date-1,now()+interval '3 seconds');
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
insert into public.vehicle_verification_documents(id,vehicle_id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('20202020-2020-4020-8020-202020202020','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','vehicle_registration','pending',null,now()+interval '4 seconds');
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
insert into public.bookings(id,driver_id,vehicle_id,status) values('18181818-1818-4818-8818-181818181818','11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','in_progress');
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
insert into public.vehicle_verification_documents(id,vehicle_id,driver_id,document_type,review_status,valid_until,submitted_at) values
 ('23232323-2323-4323-8323-232323232323','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','ekiti_vehicle_inspection','pending',current_date+90,now()+interval '5 seconds'),
 ('24242424-2424-4424-8424-242424242424','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','ekiti_vehicle_inspection','pending',current_date+90,now()+interval '6 seconds');
do $vehicle_replacement_guard$ begin
 begin
  update public.vehicle_verification_documents set review_status='approved'
  where id='21212121-2121-4121-8121-212121212121';
  raise exception 'superseded approval unexpectedly succeeded';
 exception when others then
  if sqlerrm not like 'A newer vehicle safety document exists%' then raise; end if;
 end;
end $vehicle_replacement_guard$;
update public.vehicle_verification_documents set review_status='approved'
where id='24242424-2424-4424-8424-242424242424';
do $latest_vehicle_approval$ begin
 if (select review_status from public.vehicle_verification_documents where id='24242424-2424-4424-8424-242424242424') <> 'approved' then
  raise exception 'latest vehicle document could not be approved';
 end if;
end $latest_vehicle_approval$;


-- Exercise the production driver-document insert guard for Ekiti riding permits.
create trigger guard_driver_document_expiry_trigger
before insert or update on public.driver_verification_documents
for each row execute function public.guard_driver_document_expiry();

create trigger trg_disable_driver_after_core_document_upload
after insert on public.driver_verification_documents
for each row execute function private.disable_driver_after_core_document_upload();

insert into storage.objects(bucket_id,name) values
 ('driver-documents','11111111-1111-4111-8111-111111111111/ekiti-permit-valid.pdf'),
 ('driver-documents','11111111-1111-4111-8111-111111111111/ekiti-permit-no-expiry.pdf');

update public.drivers set is_available=true where id='11111111-1111-4111-8111-111111111111';
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until,submitted_at,object_path)
values('31313131-3131-4131-8131-313131313131','11111111-1111-4111-8111-111111111111','ekiti_riding_permit','approved',(now() at time zone 'Africa/Lagos')::date+90,now(),'11111111-1111-4111-8111-111111111111/ekiti-permit-valid.pdf');
commit;

do $permit_upload$ begin
 if (select review_status from public.driver_verification_documents where id='31313131-3131-4131-8131-313131313131') <> 'pending' then
  raise exception 'New Ekiti permit upload was not forced into pending review';
 end if;
 if (select is_available from public.drivers where id='11111111-1111-4111-8111-111111111111') then
  raise exception 'Ekiti permit upload did not take the driver offline';
 end if;
end $permit_upload$;

begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $permit_expiry_guard$ begin
 begin
  insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until,submitted_at,object_path)
  values('32323232-3232-4232-8232-323232323232','11111111-1111-4111-8111-111111111111','ekiti_riding_permit','pending',null,now(),'11111111-1111-4111-8111-111111111111/ekiti-permit-no-expiry.pdf');
  raise exception 'Ekiti permit upload without expiry unexpectedly succeeded';
 exception when others then
  if sqlerrm='Ekiti permit upload without expiry unexpectedly succeeded' then raise; end if;
  if sqlerrm not like 'Enter a future expiry date for driver licence and Ekiti riding permit%' then raise; end if;
 end;
end $permit_expiry_guard$;
commit;


-- Exercise the production vehicle-document insert guard for Ekiti VIO certificates.
create trigger guard_vehicle_document_review_fields_trigger
before insert or update on public.vehicle_verification_documents
for each row execute function public.guard_vehicle_document_review_fields();

insert into storage.objects(bucket_id,name) values
 ('vehicle-documents','11111111-1111-4111-8111-111111111111/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/ekiti-vio-valid.pdf'),
 ('vehicle-documents','11111111-1111-4111-8111-111111111111/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/ekiti-vio-no-expiry.pdf');

begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
insert into public.vehicle_verification_documents(id,vehicle_id,driver_id,document_type,review_status,valid_until,submitted_at,object_path)
values('41414141-4141-4141-8141-414141414141','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','ekiti_vehicle_inspection','approved',(now() at time zone 'Africa/Lagos')::date+90,now(),'11111111-1111-4111-8111-111111111111/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/ekiti-vio-valid.pdf');
commit;

do $vio_upload$ begin
 if (select review_status from public.vehicle_verification_documents where id='41414141-4141-4141-8141-414141414141') <> 'pending' then
  raise exception 'New Ekiti VIO upload was not forced into pending review';
 end if;
end $vio_upload$;

begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $vio_expiry_guard$ begin
 begin
  insert into public.vehicle_verification_documents(id,vehicle_id,driver_id,document_type,review_status,valid_until,submitted_at,object_path)
  values('42424242-4242-4242-8242-424242424242','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','ekiti_vehicle_inspection','pending',null,now(),'11111111-1111-4111-8111-111111111111/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/ekiti-vio-no-expiry.pdf');
  raise exception 'Ekiti VIO upload without expiry unexpectedly succeeded';
 exception when others then
  if sqlerrm='Ekiti VIO upload without expiry unexpectedly succeeded' then raise; end if;
  if sqlerrm not like 'Enter a future expiry date for insurance, roadworthiness and Ekiti vehicle inspection%' then raise; end if;
 end;
end $vio_expiry_guard$;
commit;
