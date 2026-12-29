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

-- The privileged admin RPC must reject missing, malformed and expired approved evidence.
do $write_expiry$
declare v_checks jsonb; v_result jsonb;
begin
 select checks into v_checks from public.service_area_compliance
 where service_city_id='10000000-0000-4000-8000-000000000001' and service_mode='car_ride';
 v_checks:=jsonb_set(v_checks,'{insurance_liability,status}','"approved"'::jsonb);
 v_checks:=jsonb_set(v_checks,'{insurance_liability,note}','"Verified active liability cover"'::jsonb);
 v_checks:=jsonb_set(v_checks,'{vehicle_roadworthiness,note}','"Verified current roadworthiness"'::jsonb);
 begin
  perform public.admin_upsert_service_area_compliance('10000000-0000-4000-8000-000000000001','car_ride',v_checks,'Expiry validation test');
  raise exception 'Admin RPC must reject approved insurance without expiry';
 exception when others then
  if sqlerrm not like 'A valid expiry date is required for approved insurance_liability%' then raise; end if;
 end;
 v_checks:=jsonb_set(v_checks,'{insurance_liability,valid_until}','"2999-12-31"'::jsonb);
 begin
  perform public.admin_upsert_service_area_compliance('10000000-0000-4000-8000-000000000001','car_ride',v_checks,'Expiry validation test');
  raise exception 'Admin RPC must reject approved roadworthiness without expiry';
 exception when others then
  if sqlerrm not like 'A valid expiry date is required for approved vehicle_roadworthiness%' then raise; end if;
 end;
 v_checks:=jsonb_set(v_checks,'{vehicle_roadworthiness,valid_until}','"2999-12-31"'::jsonb);
 v_checks:=jsonb_set(v_checks,'{insurance_liability,valid_until}','"not-a-date"'::jsonb);
 begin
  perform public.admin_upsert_service_area_compliance('10000000-0000-4000-8000-000000000001','car_ride',v_checks,'Expiry validation test');
  raise exception 'Admin RPC must reject malformed expiry dates';
 exception when others then
  if sqlerrm not like 'Expiry date for insurance_liability must use YYYY-MM-DD%' then raise; end if;
 end;
 v_checks:=jsonb_set(v_checks,'{insurance_liability,valid_until}','"2000-01-01"'::jsonb);
 begin
  perform public.admin_upsert_service_area_compliance('10000000-0000-4000-8000-000000000001','car_ride',v_checks,'Expiry validation test');
  raise exception 'Admin RPC must reject expired evidence';
 exception when others then
  if sqlerrm not like 'Approved evidence for insurance_liability has already expired%' then raise; end if;
 end;
 v_checks:=jsonb_set(v_checks,'{insurance_liability,valid_until}','"2999-12-31"'::jsonb);
 v_result:=public.admin_upsert_service_area_compliance('10000000-0000-4000-8000-000000000001','car_ride',v_checks,'Expiry validation test');
 if (v_result->>'saved')::boolean is distinct from true then
  raise exception 'Admin RPC should save complete future-dated evidence';
 end if;
end;
$write_expiry$;

-- Exercise the public readiness snapshot consumed by driver-offer and assignment guards.
do $snapshot_expiry$
declare v_result jsonb; v_checks jsonb;
begin
 update public.service_area_compliance
 set checks=(checks #- '{insurance_liability,valid_until}' #- '{vehicle_roadworthiness,valid_until}')
   || jsonb_build_object('insurance_liability',jsonb_set(checks->'insurance_liability','{status}','"approved"'::jsonb))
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
