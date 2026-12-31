-- Motorcycle parcel delivery is a regulated courier/logistics operation.
-- Never let the privileged market-compliance writer waive legal authority or local permits
-- for this service mode. Car-ride exemptions remain subject to written, reviewed evidence.
-- Forward-only development migration; do not apply before full migration reconciliation.

begin;

create or replace function public.admin_upsert_service_area_compliance(
 p_city_id uuid,p_service_mode text,p_checks jsonb,p_notes text
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 v_key text; v_value jsonb; v_status text; v_expiry_text text; v_expiry date;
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
  if p_service_mode='motorcycle_parcel'
     and v_key in ('legal_authority','local_permits')
     and v_status='not_required' then
   raise exception 'Motorcycle parcel delivery requires approved legal-authority and local-permit evidence; these checks cannot be waived',v_key;
  end if;
  if v_status in ('approved','not_required') and char_length(btrim(coalesce(v_value->>'note','')))<10 then
   raise exception 'Evidence or reason of at least 10 characters is required for %',v_key;
  end if;
  if v_status='approved' then
   v_expiry_text:=nullif(btrim(v_value->>'valid_until'),'');
   if v_key in ('insurance_liability','vehicle_roadworthiness') and v_expiry_text is null then
    raise exception 'A valid expiry date is required for approved %',v_key;
   end if;
   if v_expiry_text is not null then
    if v_expiry_text !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' then
     raise exception 'Expiry date for % must use YYYY-MM-DD',v_key;
    end if;
    begin
     v_expiry:=v_expiry_text::date;
    exception when datetime_field_overflow or invalid_datetime_format then
     raise exception 'Expiry date for % is invalid',v_key;
    end;
    if v_expiry < (now() at time zone 'Africa/Lagos')::date then
     raise exception 'Approved evidence for % has already expired',v_key;
    end if;
   end if;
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

commit;
