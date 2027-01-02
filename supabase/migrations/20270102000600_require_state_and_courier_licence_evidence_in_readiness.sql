CREATE OR REPLACE FUNCTION private.timovo_compliance_evidence_current(
  p_key text,
  p_entry jsonb
) RETURNS boolean
LANGUAGE plpgsql
STABLE
SET search_path=''
AS $$
DECLARE
  v_expiry date;
  v_text text := p_entry->>'valid_until';
BEGIN
  IF p_entry->>'status'<>'approved' THEN RETURN true; END IF;
  IF v_text IS NULL OR btrim(v_text)='' THEN
    RETURN p_key NOT IN (
      'insurance_liability','vehicle_roadworthiness',
      'state_transport_operator_approval','nipost_courier_license'
    );
  END IF;
  IF v_text !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN RETURN false; END IF;
  BEGIN
    v_expiry:=v_text::date;
  EXCEPTION WHEN datetime_field_overflow OR invalid_datetime_format THEN
    RETURN false;
  END;
  RETURN v_expiry >= (now() at time zone 'Africa/Lagos')::date;
END;
$$;
REVOKE ALL ON FUNCTION private.timovo_compliance_evidence_current(text,jsonb)
FROM public,anon,authenticated;

-- Make the launch-readiness snapshot require explicit state transport authority
-- evidence in every market, and NIPOST CLRD licence evidence for third-party
-- motorcycle parcel delivery. This is a gate, not an approval or activation.
CREATE OR REPLACE FUNCTION private.timovo_service_area_compliance_snapshot(
  p_city_id uuid,
  p_service_mode text
) RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  WITH required(key) AS (
    SELECT unnest(
      ARRAY[
        'legal_authority',
        'state_transport_operator_approval',
        'local_permits',
        'insurance_liability',
        'driver_verification',
        'vehicle_roadworthiness',
        'safety_plan',
        'emergency_response',
        'customer_support'
      ]::text[]
      || CASE
           WHEN p_service_mode='motorcycle_parcel'
             THEN ARRAY['nipost_courier_license']::text[]
           ELSE ARRAY[]::text[]
         END
    )
  ), current_row AS (
    SELECT s.checks,s.updated_at
    FROM public.service_area_compliance s
    WHERE s.service_city_id=p_city_id
      AND s.service_mode=p_service_mode
  ), evaluated AS (
    SELECT r.key,
      coalesce(
        (
          (c.checks->r.key->>'status')='approved'
          OR (
            r.key IN ('legal_authority','local_permits')
            AND p_service_mode<>'motorcycle_parcel'
            AND (c.checks->r.key->>'status')='not_required'
          )
        )
        AND char_length(btrim(coalesce(c.checks->r.key->>'note',''))) >= 10
        AND private.timovo_compliance_evidence_current(r.key,c.checks->r.key),
        false
      ) AS complete
    FROM required r
    LEFT JOIN current_row c ON true
  )
  SELECT jsonb_build_object(
    'ready',coalesce(bool_and(e.complete),false),
    'missing_checks',coalesce(jsonb_agg(e.key ORDER BY e.key) FILTER(WHERE NOT e.complete),'[]'::jsonb),
    'updated_at',(SELECT updated_at FROM current_row)
  )
  FROM evaluated e;
$$;

REVOKE ALL ON FUNCTION private.timovo_service_area_compliance_snapshot(uuid,text)
FROM public,anon,authenticated;
