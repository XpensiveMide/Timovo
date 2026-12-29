-- Explicit evidence expiry is evaluated at read time, not only when an admin saves it.
-- Insurance and roadworthiness approvals require an ISO expiry date.
create or replace function private.timovo_compliance_evidence_current(
 p_key text, p_entry jsonb
) returns boolean language plpgsql stable set search_path='' as $$
declare v_expiry date; v_text text := p_entry->>'valid_until';
begin
 if p_entry->>'status' <> 'approved' then return true; end if;
 if v_text is null or btrim(v_text)='' then
   return p_key not in ('insurance_liability','vehicle_roadworthiness');
 end if;
 if v_text !~ '^\d{4}-\d{2}-\d{2}$' then return false; end if;
 begin v_expiry:=v_text::date;
 exception when datetime_field_overflow or invalid_datetime_format then return false;
 end;
 return v_expiry >= (now() at time zone 'Africa/Lagos')::date;
end;
$$;
revoke all on function private.timovo_compliance_evidence_current(text,jsonb) from public,anon,authenticated;

-- Replace the snapshot in place so existing SQL dependencies (including dispatch)
-- resolve to the expiry-aware implementation rather than a renamed legacy OID.
create or replace function private.timovo_service_area_compliance_snapshot(
 p_city_id uuid, p_service_mode text
) returns jsonb language sql stable security definer set search_path='' as $$
 with required(key) as (
  select unnest(array[
   'legal_authority','local_permits','insurance_liability','driver_verification',
   'vehicle_roadworthiness','safety_plan','emergency_response','customer_support'
  ]::text[])
 ), current_row as (
  select s.checks,s.updated_at from public.service_area_compliance s
  where s.service_city_id=p_city_id and s.service_mode=p_service_mode
 ), evaluated as (
  select r.key,
   coalesce(
    (
     (
      (c.checks->r.key->>'status')='approved'
      or (
       r.key in ('legal_authority','local_permits')
       and (c.checks->r.key->>'status')='not_required'
      )
     )
     and char_length(btrim(coalesce(c.checks->r.key->>'note','')))>=10
     and private.timovo_compliance_evidence_current(r.key,c.checks->r.key)
    ),false
   ) as complete
  from required r left join current_row c on true
 )
 select jsonb_build_object(
  'ready',coalesce(bool_and(e.complete),false),
  'missing_checks',coalesce(jsonb_agg(e.key order by e.key) filter(where not e.complete),'[]'::jsonb),
  'updated_at',(select updated_at from current_row)
 ) from evaluated e;
$$;
revoke all on function private.timovo_service_area_compliance_snapshot(uuid,text) from public,anon,authenticated;
