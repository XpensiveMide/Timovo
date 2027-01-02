-- Extend the MFA-protected compliance upsert to the two new non-waivable
-- evidence categories used by the launch-readiness snapshot and admin UI.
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
