-- Core safety controls cannot be waived through a "not required" compliance entry.
-- Only legal-authority and local-permit checks may be marked not applicable, with a reason.
create or replace function private.timovo_service_area_compliance_snapshot(
  p_city_id uuid,
  p_service_mode text
) returns jsonb
language sql stable security definer set search_path=''
as $$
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
          (c.checks->r.key->>'status')='approved'
          or (
            r.key in ('legal_authority','local_permits')
            and (c.checks->r.key->>'status')='not_required'
          )
        )
        and char_length(btrim(coalesce(c.checks->r.key->>'note','')))>=10,
        false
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

create or replace function public.admin_upsert_service_area_compliance(
  p_city_id uuid,p_service_mode text,p_checks jsonb,p_notes text
) returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_key text; v_value jsonb; v_status text;
begin
 if not private.timovo_session_is_active()
    or coalesce((auth.jwt()->>'aal'),'aal1')<>'aal2'
    or not exists(select 1 from public.admin_users where user_id=auth.uid()) then
   raise exception 'Active administrator session with MFA is required' using errcode='42501';
 end if;
 if p_service_mode is null or p_service_mode not in ('car_ride','motorcycle_parcel') then
   raise exception 'Invalid service mode';
 end if;
 if p_city_id is null or not exists(select 1 from public.service_cities where id=p_city_id and country='Nigeria') then
   raise exception 'Unknown Nigerian service area';
 end if;
 if p_checks is null or jsonb_typeof(p_checks)<>'object' then
   raise exception 'Compliance checks must be a JSON object';
 end if;
 if (select count(*) from jsonb_object_keys(p_checks))<>8 then
   raise exception 'All eight compliance checks are required';
 end if;
 foreach v_key in array array[
  'legal_authority','local_permits','insurance_liability','driver_verification',
  'vehicle_roadworthiness','safety_plan','emergency_response','customer_support'
 ] loop
  v_value:=p_checks->v_key;
  if v_value is null or jsonb_typeof(v_value)<>'object' then
   raise exception 'Missing compliance check: %',v_key;
  end if;
  v_status:=v_value->>'status';
  if v_status is null or v_status not in ('pending','approved','not_required','rejected') then
   raise exception 'Invalid status for %',v_key;
  end if;
  if v_status='not_required' and v_key not in ('legal_authority','local_permits') then
   raise exception 'Core safety and operating control % cannot be marked not required; verified approval evidence is mandatory',v_key;
  end if;
  if v_status in ('approved','not_required') and char_length(btrim(coalesce(v_value->>'note','')))<10 then
   raise exception 'Evidence or reason of at least 10 characters is required for %',v_key;
  end if;
 end loop;
 if char_length(coalesce(p_notes,''))>3000 then raise exception 'Notes are too long'; end if;
 insert into public.service_area_compliance(service_city_id,service_mode,checks,notes,updated_by,updated_at)
 values(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid(),now())
 on conflict(service_city_id,service_mode) do update
 set checks=excluded.checks,notes=excluded.notes,updated_by=excluded.updated_by,updated_at=now();
 insert into public.service_area_compliance_audit(service_city_id,service_mode,checks,notes,changed_by)
 values(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid());
 return jsonb_build_object('saved',true,'updated_at',now());
end;
$$;
revoke all on function public.admin_upsert_service_area_compliance(uuid,text,jsonb,text) from public,anon;
grant execute on function public.admin_upsert_service_area_compliance(uuid,text,jsonb,text) to authenticated;
