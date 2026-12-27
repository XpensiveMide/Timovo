\set ON_ERROR_STOP on
create role anon;
create role authenticated;
create role service_role;
create schema auth;
create schema private;
create schema storage;
create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
create table storage.objects(bucket_id text not null,name text not null,metadata jsonb not null default '{}'::jsonb,primary key(bucket_id,name));
alter table storage.objects enable row level security;
create table auth.users(id uuid primary key);
create or replace function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
create or replace function auth.jwt() returns jsonb language sql stable as $fn$
  select coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,'{}'::jsonb)
$fn$;
grant usage on schema auth,storage to authenticated;
grant execute on function auth.uid(),auth.jwt() to authenticated;
grant select,insert,update,delete on storage.objects to authenticated;
create or replace function private.timovo_session_is_active() returns boolean language sql stable as $fn$ select current_setting('request.jwt.claim.session_active',true)='true' $fn$;
create table public.admin_users(user_id uuid primary key references auth.users(id));
create table public.drivers(
 id uuid primary key,is_available boolean not null default false,operating_city text,operating_state text,
 verification_status text,vehicle_arrangement text
);
create table public.vehicles(
 id uuid primary key,driver_id uuid not null references public.drivers(id),vehicle_type text,verification_status text
);
create table public.bookings(
 id uuid primary key,city text,state text,service_type text,vehicle_type text,status text,
 driver_id uuid,vehicle_id uuid
);
create or replace function public.driver_has_current_license(uuid) returns boolean language sql stable as $fn$ select true $fn$;
create or replace function public.vehicle_has_current_documents(uuid) returns boolean language sql stable as $fn$ select true $fn$;
create table public.service_cities(id uuid primary key,country text,city text,state text,is_active boolean);
create table public.service_area_compliance(
 id uuid primary key default gen_random_uuid(),
 service_city_id uuid not null references public.service_cities(id) on delete cascade,
 service_mode text not null check(service_mode in ('car_ride','motorcycle_parcel')),
 checks jsonb not null default '{}'::jsonb,
 notes text not null default '',
 updated_by uuid,
 updated_at timestamptz not null default now(),
 unique(service_city_id,service_mode)
);
create table public.service_area_compliance_audit(
 id uuid primary key default gen_random_uuid(),
 service_city_id uuid not null references public.service_cities(id) on delete cascade,
 service_mode text not null,
 checks jsonb not null,notes text not null,changed_by uuid not null,changed_at timestamptz not null default now()
);
insert into storage.buckets values('service-area-compliance-evidence','service-area-compliance-evidence',false,10485760,array['application/pdf','image/jpeg','image/png']);
\i supabase/migrations/20261226010000_evidence_backed_service_area_compliance.sql
\i supabase/migrations/20261226020000_private_compliance_evidence_storage.sql
create or replace function private.timovo_service_area_dispatch_approved(p_city text,p_state text,p_service_mode text)
returns boolean language sql stable as $fn$
 select exists(
  select 1 from public.service_cities c
  where c.country='Nigeria' and c.is_active
    and lower(c.city)=lower(p_city) and lower(c.state)=lower(p_state)
    and coalesce((private.timovo_service_area_compliance_snapshot(c.id,p_service_mode)->>'ready')::boolean,false)
 )
$fn$;
\i supabase/migrations/20261226030000_recheck_compliance_at_online_and_trip_start.sql

insert into auth.users values ('11111111-1111-4111-8111-111111111111');
insert into public.admin_users values ('11111111-1111-4111-8111-111111111111');
insert into public.service_cities values ('22222222-2222-4222-8222-222222222222','Nigeria','Ado-Ekiti','Ekiti',true);
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
select set_config('request.jwt.claims','{"aal":"aal2"}',false);
select set_config('request.jwt.claim.session_active','true',false);

-- Exercise the actual Storage RLS policies under the authenticated role.
set role authenticated;
insert into storage.objects(bucket_id,name,metadata) values(
 'service-area-compliance-evidence',
 '22222222-2222-4222-8222-222222222222/car_ride/legal_authority/bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb.pdf',
 '{"mimetype":"application/pdf","size":1024}'::jsonb
);
do $test$
declare n integer;
begin
 select count(*) into n from storage.objects
 where bucket_id='service-area-compliance-evidence'
 and name='22222222-2222-4222-8222-222222222222/car_ride/legal_authority/bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb.pdf';
 if n<>1 then raise exception 'MFA administrator should read uploaded compliance evidence'; end if;
 update storage.objects set metadata='{"mimetype":"application/pdf","size":2048}'::jsonb
 where bucket_id='service-area-compliance-evidence'
 and name='22222222-2222-4222-8222-222222222222/car_ride/legal_authority/bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb.pdf';
 get diagnostics n=row_count;
 if n<>0 then raise exception 'Authenticated users must not replace evidence'; end if;
 delete from storage.objects where bucket_id='service-area-compliance-evidence'
 and name='22222222-2222-4222-8222-222222222222/car_ride/legal_authority/bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb.pdf';
 get diagnostics n=row_count;
 if n<>0 then raise exception 'Authenticated users must not delete evidence'; end if;
end $test$;
select set_config('request.jwt.claim.sub','99999999-9999-4999-8999-999999999999',false);
do $test$
begin
 begin
  insert into storage.objects(bucket_id,name,metadata) values(
   'service-area-compliance-evidence',
   '22222222-2222-4222-8222-222222222222/car_ride/legal_authority/cccccccc-cccc-4ccc-8ccc-cccccccccccc.pdf',
   '{"mimetype":"application/pdf","size":1024}'::jsonb
  );
  raise exception 'Expected non-admin evidence upload to be denied';
 exception when insufficient_privilege then null;
 end;
 if exists(select 1 from storage.objects where name like '%/cccccccc-cccc-4ccc-8ccc-cccccccccccc.pdf') then
  raise exception 'Non-admin evidence upload unexpectedly succeeded';
 end if;
end $test$;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
select set_config('request.jwt.claim.session_active','false',false);
do $test$
declare n integer;
begin
 select count(*) into n from storage.objects where bucket_id='service-area-compliance-evidence';
 if n<>0 then raise exception 'Inactive administrator session must not read evidence'; end if;
end $test$;
reset role;
select set_config('request.jwt.claim.session_active','true',false);
delete from storage.objects where name='22222222-2222-4222-8222-222222222222/car_ride/legal_authority/bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb.pdf';

do $test$
declare
  checks jsonb;
  result jsonb;
  ready boolean;
  events_count integer;
begin
  select jsonb_object_agg(k,jsonb_build_object(
    'status','approved','note','Verified by compliance reviewer',
    'issuer','Ekiti State authority','reference','PERMIT-2026-001',
    'evidence_object_key','22222222-2222-4222-8222-222222222222/car_ride/'||k||'/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa.pdf',
    'effective_at',to_char(now()-interval '1 day','YYYY-MM-DD"T"HH24:MI:SSOF'),
    'expires_at',to_char(now()+interval '30 days','YYYY-MM-DD"T"HH24:MI:SSOF')
  )) into checks
  from unnest(array['legal_authority','local_permits','insurance_liability','driver_verification',
    'vehicle_roadworthiness','safety_plan','emergency_response','customer_support']) k;

  insert into storage.objects(bucket_id,name,metadata)
  select 'service-area-compliance-evidence',
    '22222222-2222-4222-8222-222222222222/car_ride/'||k||'/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa.pdf',
    '{"mimetype":"application/pdf","size":4096}'::jsonb
  from unnest(array['legal_authority','local_permits','insurance_liability','driver_verification',
    'vehicle_roadworthiness','safety_plan','emergency_response','customer_support']) k;

  result:=public.admin_upsert_service_area_compliance(
    '22222222-2222-4222-8222-222222222222','car_ride',checks,'test compliance register'
  );
  if result->>'events_appended'<>'8' then raise exception 'Expected eight appended events'; end if;
  select (private.timovo_service_area_compliance_snapshot(
    '22222222-2222-4222-8222-222222222222','car_ride')->>'ready')::boolean into ready;
  if ready is distinct from true then raise exception 'Valid current evidence should make snapshot ready'; end if;

  insert into public.drivers(id,is_available,operating_city,operating_state,verification_status,vehicle_arrangement)
  values('33333333-3333-4333-8333-333333333333',false,'Ado-Ekiti','Ekiti','approved','own_vehicle');
  insert into public.vehicles(id,driver_id,vehicle_type,verification_status)
  values('44444444-4444-4444-8444-444444444444','33333333-3333-4333-8333-333333333333','car','approved');
  update public.drivers set is_available=true where id='33333333-3333-4333-8333-333333333333';
  insert into public.bookings(id,city,state,service_type,vehicle_type,status,driver_id,vehicle_id)
  values('55555555-5555-4555-8555-555555555555','Ado-Ekiti','Ekiti','ride','car','arrived',
    '33333333-3333-4333-8333-333333333333','44444444-4444-4444-8444-444444444444');
  update public.bookings set status='in_progress' where id='55555555-5555-4555-8555-555555555555';

  select count(*) into events_count from public.service_area_compliance_events;
  if events_count<>8 then raise exception 'Expected eight audit events, got %',events_count; end if;

  -- A metadata key without a real object must fail closed.
  update storage.objects set name='missing-object.pdf'
  where name='22222222-2222-4222-8222-222222222222/car_ride/local_permits/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa.pdf';
  select (private.timovo_service_area_compliance_snapshot(
    '22222222-2222-4222-8222-222222222222','car_ride')->>'ready')::boolean into ready;
  if ready is distinct from false then raise exception 'Missing evidence object must fail closed'; end if;
  update public.drivers set is_available=false where id='33333333-3333-4333-8333-333333333333';
  begin
    update public.drivers set is_available=true where id='33333333-3333-4333-8333-333333333333';
    raise exception 'Expected driver-online compliance gate to reject missing evidence';
  exception when others then
    if sqlerrm='Expected driver-online compliance gate to reject missing evidence' then raise; end if;
  end;
  update public.bookings set status='completed' where id='55555555-5555-4555-8555-555555555555';
  insert into public.bookings(id,city,state,service_type,vehicle_type,status,driver_id,vehicle_id)
  values('66666666-6666-4666-8666-666666666666','Ado-Ekiti','Ekiti','ride','car','arrived',
    '33333333-3333-4333-8333-333333333333','44444444-4444-4444-8444-444444444444');
  begin
    update public.bookings set status='in_progress' where id='66666666-6666-4666-8666-666666666666';
    raise exception 'Expected trip-start compliance gate to reject missing evidence';
  exception when others then
    if sqlerrm='Expected trip-start compliance gate to reject missing evidence' then raise; end if;
  end;
  update storage.objects set name='22222222-2222-4222-8222-222222222222/car_ride/local_permits/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa.pdf'
  where name='missing-object.pdf';

  -- Simulate an authority record expiring after it was accepted. The admin
  -- RPC correctly refuses to save an already-expired approval, so age the
  -- stored record directly inside this disposable test database.
  update public.service_area_compliance as s
  set checks=jsonb_set(s.checks,'{local_permits,expires_at}',
    to_jsonb(to_char(now()-interval '1 day','YYYY-MM-DD"T"HH24:MI:SSOF')))
  where s.service_city_id='22222222-2222-4222-8222-222222222222' and s.service_mode='car_ride';
  select (private.timovo_service_area_compliance_snapshot(
    '22222222-2222-4222-8222-222222222222','car_ride')->>'ready')::boolean into ready;
  if ready is distinct from false then raise exception 'Expired evidence must fail closed'; end if;

  checks:=jsonb_set(checks,'{local_permits,expires_at}',to_jsonb(to_char(now()+interval '30 days','YYYY-MM-DD"T"HH24:MI:SSOF')));
  checks:=jsonb_set(checks,'{local_permits,status}',to_jsonb('suspended'::text));
  checks:=jsonb_set(checks,'{local_permits,note}',to_jsonb('Permit suspended by authority'::text));
  perform public.admin_upsert_service_area_compliance(
    '22222222-2222-4222-8222-222222222222','car_ride',checks,'suspension regression'
  );
  select (private.timovo_service_area_compliance_snapshot(
    '22222222-2222-4222-8222-222222222222','car_ride')->>'ready')::boolean into ready;
  if ready is distinct from false then raise exception 'Suspended evidence must fail closed'; end if;
  select count(*) into events_count from public.service_area_compliance_events where new_status='suspended';
  if events_count<>1 then raise exception 'Suspension event was not recorded'; end if;

  -- A documented exception may satisfy a check; a pending check must never do so.
  checks:=jsonb_set(checks,'{local_permits,status}',to_jsonb('approved'::text));
  checks:=jsonb_set(checks,'{local_permits,expires_at}',to_jsonb(to_char(now()+interval '30 days','YYYY-MM-DD"T"HH24:MI:SSOF')));
  checks:=jsonb_set(checks,'{customer_support,status}',to_jsonb('not_required'::text));
  checks:=jsonb_set(checks,'{customer_support,note}',to_jsonb('Not legally required for this pilot'::text));
  perform public.admin_upsert_service_area_compliance(
    '22222222-2222-4222-8222-222222222222','car_ride',checks,'documented exception regression'
  );
  select (private.timovo_service_area_compliance_snapshot(
    '22222222-2222-4222-8222-222222222222','car_ride')->>'ready')::boolean into ready;
  if ready is distinct from true then raise exception 'A properly documented not_required check should be accepted'; end if;

  checks:=jsonb_set(checks,'{customer_support,status}',to_jsonb('pending'::text));
  checks:=jsonb_set(checks,'{customer_support,note}',to_jsonb('Awaiting review'::text));
  perform public.admin_upsert_service_area_compliance(
    '22222222-2222-4222-8222-222222222222','car_ride',checks,'pending status regression'
  );
  select (private.timovo_service_area_compliance_snapshot(
    '22222222-2222-4222-8222-222222222222','car_ride')->>'ready')::boolean into ready;
  if ready is distinct from false then raise exception 'A pending check must fail closed'; end if;

  begin
    update public.service_area_compliance_events set reason='tampered' where check_key='legal_authority';
    raise exception 'Expected append-only mutation to be rejected';
  exception when others then
    if sqlerrm='Expected append-only mutation to be rejected' then raise; end if;
  end;
end $test$;
select 'Evidence-backed compliance database integration checks passed.' as result;
