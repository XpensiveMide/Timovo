-- Extend the MFA-protected compliance upsert to ten required checks, preserving
-- the existing expiry validation and adding non-waivable state / NIPOST gates.
CREATE OR REPLACE FUNCTION public.admin_upsert_service_area_compliance(
  p_city_id uuid,
  p_service_mode text,
  p_checks jsonb,
  p_notes text
) RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=''
AS $$
DECLARE
  v_key text;
  v_value jsonb;
  v_status text;
  v_expiry_text text;
  v_expiry date;
  v_required_keys text[] := ARRAY[
    'legal_authority',
    'state_transport_operator_approval',
    'nipost_courier_license',
    'local_permits',
    'insurance_liability',
    'driver_verification',
    'vehicle_roadworthiness',
    'safety_plan',
    'emergency_response',
    'customer_support'
  ];
BEGIN
  IF NOT private.timovo_session_is_active()
     OR coalesce((auth.jwt()->>'aal'),'aal1')<>'aal2'
     OR NOT EXISTS(SELECT 1 FROM public.admin_users WHERE user_id=auth.uid()) THEN
    RAISE EXCEPTION 'Active administrator session with MFA is required' USING errcode='42501';
  END IF;
  IF p_service_mode IS NULL OR p_service_mode NOT IN ('car_ride','motorcycle_parcel') THEN
    RAISE EXCEPTION 'Invalid service mode';
  END IF;
  IF p_city_id IS NULL OR NOT EXISTS(
    SELECT 1 FROM public.service_cities WHERE id=p_city_id AND country='Nigeria'
  ) THEN
    RAISE EXCEPTION 'Unknown Nigerian service area';
  END IF;
  IF p_checks IS NULL OR jsonb_typeof(p_checks)<>'object' THEN
    RAISE EXCEPTION 'Compliance checks must be a JSON object';
  END IF;
  IF (SELECT count(*) FROM jsonb_object_keys(p_checks))<>cardinality(v_required_keys) THEN
    RAISE EXCEPTION 'All ten compliance checks are required';
  END IF;

  FOREACH v_key IN ARRAY v_required_keys LOOP
    v_value:=p_checks->v_key;
    IF v_value IS NULL OR jsonb_typeof(v_value)<>'object' THEN
      RAISE EXCEPTION 'Missing compliance check: %',v_key;
    END IF;
    v_status:=v_value->>'status';
    IF v_status IS NULL OR v_status NOT IN ('pending','approved','not_required','rejected') THEN
      RAISE EXCEPTION 'Invalid status for %',v_key;
    END IF;
    IF v_status='not_required' AND v_key NOT IN ('legal_authority','local_permits') THEN
      RAISE EXCEPTION 'Compliance check % cannot be waived',v_key;
    END IF;
    IF v_status IN ('approved','not_required')
       AND char_length(btrim(coalesce(v_value->>'note','')))<10 THEN
      RAISE EXCEPTION 'Evidence or reason of at least 10 characters is required for %',v_key;
    END IF;
    IF v_status='approved' THEN
      v_expiry_text:=nullif(btrim(v_value->>'valid_until'),'');
      IF v_key IN (
        'insurance_liability','vehicle_roadworthiness',
        'state_transport_operator_approval','nipost_courier_license'
      ) AND v_expiry_text IS NULL THEN
        RAISE EXCEPTION 'A valid expiry date is required for approved %',v_key;
      END IF;
      IF v_expiry_text IS NOT NULL THEN
        IF v_expiry_text !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN
          RAISE EXCEPTION 'Expiry date for % must use YYYY-MM-DD',v_key;
        END IF;
        BEGIN
          v_expiry:=v_expiry_text::date;
        EXCEPTION WHEN datetime_field_overflow OR invalid_datetime_format THEN
          RAISE EXCEPTION 'Expiry date for % is invalid',v_key;
        END;
        IF v_expiry < (now() at time zone 'Africa/Lagos')::date THEN
          RAISE EXCEPTION 'Approved evidence for % has already expired',v_key;
        END IF;
      END IF;
    END IF;
  END LOOP;

  IF char_length(coalesce(p_notes,''))>3000 THEN
    RAISE EXCEPTION 'Notes are too long';
  END IF;

  INSERT INTO public.service_area_compliance(
    service_city_id,service_mode,checks,notes,updated_by,updated_at
  )
  VALUES(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid(),now())
  ON CONFLICT(service_city_id,service_mode) DO UPDATE
  SET checks=excluded.checks,notes=excluded.notes,updated_by=excluded.updated_by,updated_at=now();

  INSERT INTO public.service_area_compliance_audit(
    service_city_id,service_mode,checks,notes,changed_by
  )
  VALUES(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid());

  RETURN jsonb_build_object('saved',true,'updated_at',now());
END;
$$;

REVOKE ALL ON FUNCTION public.admin_upsert_service_area_compliance(uuid,text,jsonb,text)
FROM public,anon;
GRANT EXECUTE ON FUNCTION public.admin_upsert_service_area_compliance(uuid,text,jsonb,text)
TO authenticated;

-- Permit the two new check categories in the private evidence register.
ALTER TABLE public.service_area_compliance_evidence
  DROP CONSTRAINT IF EXISTS service_area_compliance_evidence_check_key_check;
ALTER TABLE public.service_area_compliance_evidence
  ADD CONSTRAINT service_area_compliance_evidence_check_key_check
  CHECK(check_key IN (
    'legal_authority','state_transport_operator_approval','nipost_courier_license',
    'local_permits','insurance_liability','driver_verification',
    'vehicle_roadworthiness','safety_plan','emergency_response','customer_support'
  ));

-- Extend the evidence-registration RPC's allowlist without changing its storage,
-- ownership, expiry, MIME-type or MFA safeguards.
DO $migration$
DECLARE
  v_definition text;
  v_old text := $old$
p_check_key not in ('legal_authority','local_permits','insurance_liability','driver_verification','vehicle_roadworthiness','safety_plan','emergency_response','customer_support')
$old$;
  v_new text := $new$
p_check_key not in ('legal_authority','state_transport_operator_approval','nipost_courier_license','local_permits','insurance_liability','driver_verification','vehicle_roadworthiness','safety_plan','emergency_response','customer_support')
$new$;
BEGIN
  v_definition:=pg_get_functiondef(
    'public.admin_register_service_area_compliance_evidence(uuid,text,text,text,text,text,text,date,date)'::regprocedure
  );
  IF position('state_transport_operator_approval' in v_definition)>0
     AND position('nipost_courier_license' in v_definition)>0 THEN
    RAISE NOTICE 'Compliance evidence registration already supports the new categories';
    RETURN;
  END IF;
  IF position(v_old in v_definition)=0 THEN
    RAISE EXCEPTION 'Compliance evidence allowlist changed; refusing unsafe function patch';
  END IF;
  EXECUTE replace(v_definition,v_old,v_new);
END
$migration$;
