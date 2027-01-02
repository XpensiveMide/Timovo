-- Make state transport and NIPOST evidence explicit, non-waivable readiness
-- gates. Revalidate the private evidence record itself at read/dispatch time so
-- a later rejection or expiry cannot leave a city marked ready.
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
  IF p_entry->>'status'<>'approved' THEN
    RETURN true;
  END IF;
  IF v_text IS NULL OR btrim(v_text)='' THEN
    RETURN p_key NOT IN (
      'insurance_liability','vehicle_roadworthiness',
      'state_transport_operator_approval','nipost_courier_license'
    );
  END IF;
  IF v_text !~ '^\d{4}-\d{2}-\d{2}$' THEN
    RETURN false;
  END IF;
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

CREATE OR REPLACE FUNCTION private.timovo_service_area_evidence_current(
  p_city_id uuid,
  p_service_mode text,
  p_key text,
  p_entry jsonb
) RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path=''
AS $$
DECLARE
  v_id_text text := p_entry->>'evidence_id';
  v_evidence_id uuid;
  v_evidence public.service_area_compliance_evidence%rowtype;
BEGIN
  IF p_entry->>'status' NOT IN ('approved','not_required') THEN
    RETURN true;
  END IF;
  IF v_id_text IS NULL
     OR v_id_text !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$' THEN
    RETURN false;
  END IF;
  v_evidence_id:=v_id_text::uuid;
  SELECT * INTO v_evidence
  FROM public.service_area_compliance_evidence e
  WHERE e.id=v_evidence_id
    AND e.service_city_id=p_city_id
    AND e.service_mode=p_service_mode
    AND e.check_key=p_key
    AND e.review_status='verified'
    AND (e.valid_until IS NULL OR e.valid_until >= (now() at time zone 'Africa/Lagos')::date);
  IF NOT FOUND THEN
    RETURN false;
  END IF;
  IF p_entry->>'status'='approved' AND p_key IN (
    'insurance_liability','vehicle_roadworthiness',
    'state_transport_operator_approval','nipost_courier_license'
  ) AND v_evidence.valid_until IS NULL THEN
    RETURN false;
  END IF;
  RETURN private.timovo_compliance_evidence_current(p_key,p_entry);
END;
$$;
REVOKE ALL ON FUNCTION private.timovo_service_area_evidence_current(uuid,text,text,jsonb)
FROM public,anon,authenticated;

CREATE OR REPLACE FUNCTION private.timovo_service_area_compliance_snapshot(
  p_city_id uuid,
  p_service_mode text
) RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path=''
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
          (
            (c.checks->r.key->>'status')='approved'
            OR (
              r.key IN ('legal_authority','local_permits')
              AND p_service_mode<>'motorcycle_parcel'
              AND (c.checks->r.key->>'status')='not_required'
            )
          )
          AND char_length(btrim(coalesce(c.checks->r.key->>'note','')))>=10
          AND private.timovo_compliance_evidence_current(r.key,c.checks->r.key)
          AND private.timovo_service_area_evidence_current(
            p_city_id,p_service_mode,r.key,c.checks->r.key
          )
        ),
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
