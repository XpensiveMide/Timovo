-- Run after TIMOVO migrations 20270102000400 through 20270102000700
-- in the disposable full-schema replay database only.
BEGIN;
DO $first_wave_regulatory$
DECLARE
  v_city_id uuid;
  v_car jsonb;
  v_parcel jsonb;
BEGIN
  INSERT INTO public.service_cities(city,state,country,is_active)
  VALUES('TIMOVO CI Regulatory Gate','Oyo','Nigeria',false)
  RETURNING id INTO v_city_id;

  v_car:=private.timovo_service_area_compliance_snapshot(v_city_id,'car_ride');
  v_parcel:=private.timovo_service_area_compliance_snapshot(v_city_id,'motorcycle_parcel');

  IF (v_car->>'ready')::boolean IS DISTINCT FROM false
     OR NOT (v_car->'missing_checks' ? 'state_transport_operator_approval')
     OR (v_car->'missing_checks' ? 'nipost_courier_license') THEN
    RAISE EXCEPTION 'Car ride must require state transport approval but not a NIPOST courier licence';
  END IF;
  IF (v_parcel->>'ready')::boolean IS DISTINCT FROM false
     OR NOT (v_parcel->'missing_checks' ? 'state_transport_operator_approval')
     OR NOT (v_parcel->'missing_checks' ? 'nipost_courier_license') THEN
    RAISE EXCEPTION 'Motorcycle parcel must require both state transport approval and NIPOST courier licence';
  END IF;

  IF private.timovo_compliance_evidence_current(
       'state_transport_operator_approval','{"status":"approved"}'::jsonb
     ) THEN
    RAISE EXCEPTION 'State transport approval without expiry must fail closed';
  END IF;
  IF private.timovo_compliance_evidence_current(
       'nipost_courier_license','{"status":"approved","valid_until":"2000-01-01"}'::jsonb
     ) THEN
    RAISE EXCEPTION 'Expired NIPOST courier licence must fail closed';
  END IF;
  IF NOT private.timovo_compliance_evidence_current(
       'nipost_courier_license','{"status":"approved","valid_until":"2999-12-31"}'::jsonb
     ) THEN
    RAISE EXCEPTION 'Current NIPOST courier licence evidence should pass expiry evaluation';
  END IF;

  IF private.timovo_service_area_evidence_current(
       v_city_id,'motorcycle_parcel','nipost_courier_license',
       '{"status":"approved","evidence_id":"11111111-1111-4111-8111-111111111111","valid_until":"2999-12-31"}'::jsonb
     ) THEN
    RAISE EXCEPTION 'A licence approval without a verified city/service-bound evidence row must fail closed';
  END IF;

  IF has_function_privilege('anon','private.timovo_compliance_evidence_current(text,jsonb)','EXECUTE')
     OR has_function_privilege('authenticated','private.timovo_compliance_evidence_current(text,jsonb)','EXECUTE') THEN
    RAISE EXCEPTION 'Internal compliance evidence expiry helper must not be executable by client roles';
  END IF;
END
$first_wave_regulatory$;
ROLLBACK;
