-- Exercise the protected FairFare readiness function against synthetic data only.
-- Restore this fixture's admin identity/session helpers because the preceding
-- payout-ledger RLS test intentionally installs a different request-context fixture.
create or replace function auth.uid()
returns uuid language sql stable
as $$ select '00000000-0000-4000-8000-000000000001'::uuid $$;

create or replace function auth.jwt()
returns jsonb language sql stable
as $$ select '{"aal":"aal2"}'::jsonb $$;

create or replace function private.timovo_session_is_active()
returns boolean language sql stable
as $$ select true $$;

insert into public.drivers(id,verification_status,is_available,operating_state,operating_city)
values ('10000000-0000-4000-8000-000000000001','approved',true,'Ekiti','Ado-Ekiti');
insert into public.vehicles(id,driver_id,vehicle_type,verification_status)
values ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','car','approved');
insert into public.vehicle_cost_profiles(
  driver_id,vehicle_id,litres_per_100km,maintenance_per_km,depreciation_per_km,
  driver_time_value_per_hour,trip_overhead,target_driver_earnings,vehicle_access_type,
  vehicle_access_cost_per_trip,fuel_type
) values (
  '10000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001',
  8,20,15,2500,300,5000,'owned',0,'petrol'
);
insert into public.fairfare_fuel_prices(country,state,city,fuel_type,price_per_litre,currency,source_name,source_url,observed_at,verified_at)
values
 ('Nigeria','Ekiti','Ado-Ekiti','petrol',650,'NGN','Verified source','https://example.org/fuel/petrol',now(),now()),
 ('Nigeria','Ekiti','Ado-Ekiti','diesel',1100,'NGN','Verified source','https://example.org/fuel/diesel',now(),now());
insert into public.driver_payout_recipients(driver_id,status,currency,recipient_code,confirmed_by_driver_at)
values ('10000000-0000-4000-8000-000000000001','active','NGN','RCP_TEST_001',now());
insert into public.service_cities(country,state,city,is_active)
values ('Nigeria','Ekiti','Ado-Ekiti',true);

do $$
declare result jsonb;
begin
  result:=public.admin_get_fairfare_readiness();
  if result->>'approved_drivers'<>'1' then raise exception 'approved driver count mismatch: %',result; end if;
  if result->>'available_approved_drivers'<>'1' then raise exception 'available approved driver count mismatch: %',result; end if;
  if result->>'approved_vehicles'<>'1' then raise exception 'approved vehicle count mismatch: %',result; end if;
  if result->>'complete_approved_driver_cost_profiles'<>'1' then raise exception 'cost profile count mismatch: %',result; end if;
  if result->>'fresh_verified_fuel_price_records'<>'2' then raise exception 'fresh fuel evidence count mismatch: %',result; end if;
  if result->>'active_confirmed_ngn_payout_recipients'<>'1' then raise exception 'confirmed recipient count mismatch: %',result; end if;
  if result->>'active_nigerian_service_cities'<>'1' then raise exception 'active city count mismatch: %',result; end if;
  if jsonb_array_length(result->'fuel_coverage_gaps')<>0 then raise exception 'valid petrol and diesel coverage should have no gaps: %',result; end if;
end $$;

-- HTTP, missing URLs, short names, zero/NaN/infinite prices, and future observation or verification times must not increase the trusted count.
insert into public.fairfare_fuel_prices(country,state,city,fuel_type,price_per_litre,currency,source_name,source_url,observed_at,verified_at)
values
 ('Nigeria','Ekiti','Ado-Ekiti','petrol',700,'NGN','HTTP source','http://example.org/fuel',now(),now()),
 ('Nigeria','Ekiti','Ado-Ekiti','petrol',700,'NGN','Future source','https://example.org/future',now()+interval '1 day',now()),
 ('Nigeria','Ekiti','Ado-Ekiti','petrol',700,'NGN','Missing URL',null,now(),now()),
 ('Nigeria','Ekiti','Ado-Ekiti','petrol',700,'NGN','Future verification','https://example.org/future-verification',now(),now()+interval '1 day'),
 ('Nigeria','Ekiti','Ado-Ekiti','petrol',0,'NGN','Zero price','https://example.org/zero',now(),now()),
 ('Nigeria','Ekiti','Ado-Ekiti','petrol',700,'NGN','x','https://example.org/short-name',now(),now()),
 ('Nigeria','Ekiti','Ado-Ekiti','petrol','Infinity'::numeric,'NGN','Infinite price','https://example.org/infinity',now(),now()),
 ('Nigeria','Ekiti','Ado-Ekiti','petrol','NaN'::numeric,'NGN','NaN price','https://example.org/nan',now(),now());

do $$
declare result jsonb;
begin
  result:=public.admin_get_fairfare_readiness();
  if result->>'fresh_verified_fuel_price_records'<>'2' then raise exception 'invalid fuel evidence was counted: %',result; end if;
  if jsonb_array_length(result->'fuel_coverage_gaps')<>0 then raise exception 'invalid duplicate evidence changed valid market coverage: %',result; end if;
end $$;

insert into public.service_cities(country,state,city,is_active)
values ('Nigeria','Ondo','Akure',true);

do $$
declare result jsonb;
begin
  result:=public.admin_get_fairfare_readiness();
  if jsonb_array_length(result->'fuel_coverage_gaps')<>1 then raise exception 'missing market fuel evidence was not surfaced: %',result; end if;
  if jsonb_array_length(result->'fuel_coverage_gaps'->0->'missing_fuel_types')<>2 then raise exception 'both missing fuel types must be reported: %',result; end if;
end $$;

create or replace function auth.jwt()
returns jsonb language sql stable
as $$ select '{"aal":"aal1"}'::jsonb $$;
do $$
begin
  perform public.admin_get_fairfare_readiness();
  raise exception 'MFA gate did not reject AAL1';
exception when insufficient_privilege then null;
end $$;

create or replace function auth.jwt()
returns jsonb language sql stable
as $$ select '{"aal":"aal2"}'::jsonb $$;
create or replace function private.timovo_session_is_active()
returns boolean language sql stable
as $$ select false $$;
do $$
begin
  perform public.admin_get_fairfare_readiness();
  raise exception 'inactive session gate did not reject the request';
exception when insufficient_privilege then null;
end $$;
