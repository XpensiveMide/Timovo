-- Run after the core controls migration and expiry migration in a disposable database.
do $$
begin
 if private.timovo_compliance_evidence_current('insurance_liability','{"status":"approved"}') then
  raise exception 'Missing insurance expiry must fail closed';
 end if;
 if private.timovo_compliance_evidence_current('vehicle_roadworthiness','{"status":"approved","valid_until":"2000-01-01"}') then
  raise exception 'Expired roadworthiness must fail closed';
 end if;
 if private.timovo_compliance_evidence_current('insurance_liability','{"status":"approved","valid_until":"not-a-date"}') then
  raise exception 'Malformed expiry must fail closed';
 end if;
 if not private.timovo_compliance_evidence_current('insurance_liability','{"status":"approved","valid_until":"2999-12-31"}') then
  raise exception 'Future expiry must pass';
 end if;
 if not private.timovo_compliance_evidence_current('legal_authority','{"status":"not_required"}') then
  raise exception 'Documented exemption remains governed by existing gate';
 end if;
end;
$$;

-- Exercise the public readiness snapshot consumed by driver-offer and assignment guards.
do $snapshot_expiry$
declare v_result jsonb; v_checks jsonb;
begin
 update public.service_area_compliance
 set checks=jsonb_set(checks,'{insurance_liability,status}','"approved"'::jsonb)
 where service_city_id='10000000-0000-4000-8000-000000000001' and service_mode='car_ride';
 v_result:=private.timovo_service_area_compliance_snapshot('10000000-0000-4000-8000-000000000001','car_ride');
 if (v_result->>'ready')::boolean is distinct from false
    or not (v_result->'missing_checks' ? 'insurance_liability')
    or not (v_result->'missing_checks' ? 'vehicle_roadworthiness') then
  raise exception 'Snapshot must block approved insurance and roadworthiness without expiry';
 end if;
 select checks into v_checks from public.service_area_compliance
 where service_city_id='10000000-0000-4000-8000-000000000001' and service_mode='car_ride';
 v_checks:=jsonb_set(v_checks,'{insurance_liability,valid_until}','"2999-12-31"'::jsonb);
 v_checks:=jsonb_set(v_checks,'{vehicle_roadworthiness,valid_until}','"2999-12-31"'::jsonb);
 update public.service_area_compliance set checks=v_checks
 where service_city_id='10000000-0000-4000-8000-000000000001' and service_mode='car_ride';
 v_result:=private.timovo_service_area_compliance_snapshot('10000000-0000-4000-8000-000000000001','car_ride');
 if (v_result->>'ready')::boolean is distinct from true then
  raise exception 'Snapshot should pass when all mandatory evidence has future expiry';
 end if;
 v_checks:=jsonb_set(v_checks,'{insurance_liability,valid_until}','"2000-01-01"'::jsonb);
 update public.service_area_compliance set checks=v_checks
 where service_city_id='10000000-0000-4000-8000-000000000001' and service_mode='car_ride';
 v_result:=private.timovo_service_area_compliance_snapshot('10000000-0000-4000-8000-000000000001','car_ride');
 if (v_result->>'ready')::boolean is distinct from false
    or not (v_result->'missing_checks' ? 'insurance_liability') then
  raise exception 'Snapshot must reject expired insurance evidence';
 end if;
end;
$snapshot_expiry$;
