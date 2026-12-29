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

-- Preserve the existing snapshot contract and add expiry as an independent fail-closed gate.
alter function private.timovo_service_area_compliance_snapshot(uuid,text)
 rename to timovo_service_area_compliance_snapshot_before_expiry;
revoke all on function private.timovo_service_area_compliance_snapshot_before_expiry(uuid,text) from public,anon,authenticated;
create function private.timovo_service_area_compliance_snapshot(p_city_id uuid,p_service_mode text)
returns jsonb language sql stable security definer set search_path='' as $$
 with base as (
  select private.timovo_service_area_compliance_snapshot_before_expiry(p_city_id,p_service_mode) as result
 ), expired as (
  select coalesce(jsonb_agg(k order by k),'[]'::jsonb) as keys
  from public.service_area_compliance s
  cross join lateral jsonb_object_keys(s.checks) k
  where s.service_city_id=p_city_id and s.service_mode=p_service_mode
    and not private.timovo_compliance_evidence_current(k,s.checks->k)
 )
 select base.result || jsonb_build_object(
  'ready',coalesce((base.result->>'ready')::boolean,false) and jsonb_array_length(expired.keys)=0,
  'missing_checks',(select coalesce(jsonb_agg(distinct x order by x),'[]'::jsonb)
    from jsonb_array_elements_text(coalesce(base.result->'missing_checks','[]'::jsonb)||expired.keys) x)
 ) from base cross join expired;
$$;
revoke all on function private.timovo_service_area_compliance_snapshot(uuid,text) from public,anon,authenticated;
