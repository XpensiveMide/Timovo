-- Private, MFA-admin-only evidence storage for service-area compliance.
-- Branch-only: do not apply to production until the complete release is approved.
begin;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values(
  'service-area-compliance-evidence',
  'service-area-compliance-evidence',
  false,
  10485760,
  array['application/pdf','image/jpeg','image/png','image/heic','image/heif']::text[]
)
on conflict(id) do update set
  name=excluded.name,
  public=false,
  file_size_limit=excluded.file_size_limit,
  allowed_mime_types=excluded.allowed_mime_types;

-- Validate canonical city/service/check/file paths. The storage bucket itself
-- enforces the 10 MB and MIME limits; this helper additionally scopes folders.
create or replace function private.timovo_compliance_evidence_path_is_valid(p_name text)
returns boolean
language plpgsql stable security definer set search_path=''
as $$
declare
  v_city text:=split_part(coalesce(p_name,''),'/',1);
  v_mode text:=split_part(coalesce(p_name,''),'/',2);
  v_check text:=split_part(coalesce(p_name,''),'/',3);
  v_file text:=split_part(coalesce(p_name,''),'/',4);
begin
  if array_length(string_to_array(coalesce(p_name,''),'/'),1)<>4
     or v_city !~ '^[0-9a-fA-F-]{36}$'
     or v_mode not in ('car_ride','motorcycle_parcel')
     or v_check not in ('legal_authority','local_permits','insurance_liability','driver_verification',
       'vehicle_roadworthiness','safety_plan','emergency_response','customer_support')
     or v_file !~ '^[0-9a-fA-F-]{36}\.(pdf|jpg|jpeg|png|heic|heif)$' then
    return false;
  end if;
  return exists(select 1 from public.service_cities c where c.id::text=v_city and c.country='Nigeria');
end $$;
revoke all on function private.timovo_compliance_evidence_path_is_valid(text) from public,anon,authenticated;

create or replace function private.timovo_compliance_evidence_admin_access(p_name text)
returns boolean
language sql stable security definer set search_path=''
as $$
  select auth.uid() is not null
    and private.timovo_session_is_active()
    and coalesce(auth.jwt()->>'aal','aal1')='aal2'
    and exists(select 1 from public.admin_users a where a.user_id=auth.uid())
    and private.timovo_compliance_evidence_path_is_valid(p_name);
$$;
revoke all on function private.timovo_compliance_evidence_admin_access(text) from public,anon;
grant usage on schema private to authenticated;
grant execute on function private.timovo_compliance_evidence_admin_access(text) to authenticated;

drop policy if exists "TIMOVO compliance evidence admin upload" on storage.objects;
drop policy if exists "TIMOVO compliance evidence admin read" on storage.objects;
drop policy if exists "TIMOVO compliance evidence restrict all access" on storage.objects;

create policy "TIMOVO compliance evidence admin upload"
on storage.objects for insert to authenticated
with check (
  bucket_id='service-area-compliance-evidence'
  and private.timovo_compliance_evidence_admin_access(name)
);

create policy "TIMOVO compliance evidence admin read"
on storage.objects for select to authenticated
using (
  bucket_id='service-area-compliance-evidence'
  and private.timovo_compliance_evidence_admin_access(name)
);

-- Restrictive policy prevents a broader permissive storage.objects policy from
-- accidentally making this bucket public or writable by non-admin users.
create policy "TIMOVO compliance evidence restrict all access"
on storage.objects as restrictive for all to authenticated
using (
  bucket_id <> 'service-area-compliance-evidence'
  or private.timovo_compliance_evidence_admin_access(name)
)
with check (
  bucket_id <> 'service-area-compliance-evidence'
  or private.timovo_compliance_evidence_admin_access(name)
);

-- Restrictive policies apply to the whole table, so explicitly allow rows in
-- every other bucket while denying mutation of compliance evidence objects.
create policy "TIMOVO compliance evidence immutable updates"
on storage.objects as restrictive for update to authenticated
using (bucket_id <> 'service-area-compliance-evidence')
with check (bucket_id <> 'service-area-compliance-evidence');

create policy "TIMOVO compliance evidence immutable deletes"
on storage.objects as restrictive for delete to authenticated
using (bucket_id <> 'service-area-compliance-evidence');

-- Replace the earlier metadata-only check: an approved record now requires an
-- actual object in this private bucket at the exact city/service/check path.
create or replace function private.timovo_compliance_check_is_current(
  p_check jsonb,p_city_id uuid,p_service_mode text,p_check_key text
)
returns boolean
language plpgsql stable security definer set search_path=''
as $$
declare
  v_effective timestamptz;
  v_expires timestamptz;
  v_object_key text;
begin
  if p_check->>'status'='not_required' then
    return char_length(btrim(coalesce(p_check->>'note','')))>=10;
  end if;
  if p_check->>'status'<>'approved' then return false; end if;
  v_object_key:=p_check->>'evidence_object_key';
  if char_length(btrim(coalesce(p_check->>'note','')))<10
     or char_length(btrim(coalesce(p_check->>'issuer','')))<2
     or char_length(btrim(coalesce(p_check->>'reference','')))<3
     or coalesce(p_check->>'effective_at','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T'
     or coalesce(p_check->>'expires_at','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T'
     or p_city_id is null
     or p_service_mode not in ('car_ride','motorcycle_parcel')
     or p_check_key not in ('legal_authority','local_permits','insurance_liability','driver_verification',
       'vehicle_roadworthiness','safety_plan','emergency_response','customer_support')
     or v_object_key !~ ('^'||p_city_id::text||'/'||p_service_mode||'/'||p_check_key||'/[0-9a-fA-F-]{36}\.(pdf|jpg|jpeg|png)$') then
    return false;
  end if;
  begin
    v_effective:=(p_check->>'effective_at')::timestamptz;
    v_expires:=(p_check->>'expires_at')::timestamptz;
  exception when others then
    return false;
  end;
  if v_effective>now() or v_expires<=now() or v_expires<=v_effective then return false; end if;
  return exists(
    select 1
    from storage.objects o
    join storage.buckets b on b.id=o.bucket_id
    where o.bucket_id='service-area-compliance-evidence'
      and o.name=v_object_key
      and b.public=false
      and b.file_size_limit=10485760
      and b.allowed_mime_types @> array[coalesce(o.metadata->>'mimetype','')]::text[]
      and coalesce((o.metadata->>'size')::bigint,0) between 1 and 10485760
      and coalesce(o.metadata->>'mimetype','') in ('application/pdf','image/jpeg','image/png','image/heic','image/heif')
  );
exception when others then
  return false;
end $$;
revoke all on function private.timovo_compliance_check_is_current(jsonb,uuid,text,text) from public,anon,authenticated;

create or replace function private.timovo_service_area_compliance_snapshot(
  p_city_id uuid,p_service_mode text
) returns jsonb language sql stable security definer set search_path=''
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
      coalesce(private.timovo_compliance_check_is_current(c.checks->r.key,p_city_id,p_service_mode,r.key),false) as complete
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
declare
  v_key text;
  v_check jsonb;
  v_status text;
  v_prior jsonb;
  v_prior_status text;
  v_event text;
begin
  if not private.timovo_session_is_active()
     or coalesce(auth.jwt()->>'aal','aal1')<>'aal2'
     or not exists(select 1 from public.admin_users where user_id=auth.uid()) then
    raise exception 'Active administrator session with MFA is required' using errcode='42501';
  end if;
  if p_service_mode is null or p_service_mode not in ('car_ride','motorcycle_parcel')
     or p_city_id is null
     or not exists(select 1 from public.service_cities where id=p_city_id and country='Nigeria') then
    raise exception 'Invalid Nigerian city/service selection';
  end if;
  if p_checks is null or jsonb_typeof(p_checks)<>'object'
     or (select count(*) from jsonb_object_keys(p_checks))<>8 then
    raise exception 'All eight compliance checks are required';
  end if;
  if char_length(coalesce(p_notes,''))>3000 then raise exception 'Notes are too long'; end if;
  perform pg_advisory_xact_lock(hashtextextended(p_city_id::text||':'||p_service_mode,0));
  select checks into v_prior from public.service_area_compliance
   where service_city_id=p_city_id and service_mode=p_service_mode for update;

  foreach v_key in array array[
    'legal_authority','local_permits','insurance_liability','driver_verification',
    'vehicle_roadworthiness','safety_plan','emergency_response','customer_support'
  ] loop
    v_check:=p_checks->v_key;
    if v_check is null or jsonb_typeof(v_check)<>'object' then raise exception 'Missing compliance check: %',v_key; end if;
    v_status:=v_check->>'status';
    if v_status is null or v_status not in ('pending','approved','not_required','rejected','suspended','revoked') then
      raise exception 'Invalid status for %',v_key;
    end if;
    if v_status in ('approved','not_required','rejected','suspended','revoked')
       and char_length(btrim(coalesce(v_check->>'note','')))<10 then
      raise exception 'A documented reason is required for %',v_key;
    end if;
    if v_status='approved' and not private.timovo_compliance_check_is_current(v_check,p_city_id,p_service_mode,v_key) then
      raise exception 'Approved check % requires a matching uploaded private evidence file, issuer, reference and current dates',v_key;
    end if;
    v_prior_status:=v_prior->v_key->>'status';
    v_event:=case when v_status='approved' and v_prior_status='approved' then 'renewed'
      when v_status='approved' then 'approved' when v_status='rejected' then 'rejected'
      when v_status='suspended' then 'suspended' when v_status='revoked' then 'revoked' else 'reviewed' end;
    insert into public.service_area_compliance_events(
      service_city_id,service_mode,check_key,prior_status,new_status,event_type,evidence_snapshot,reason,actor_id
    ) values(p_city_id,p_service_mode,v_key,v_prior_status,v_status,v_event,
      coalesce(v_check,'{}'::jsonb),coalesce(v_check->>'note',''),auth.uid());
  end loop;

  insert into public.service_area_compliance(service_city_id,service_mode,checks,notes,updated_by,updated_at)
  values(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid(),now())
  on conflict(service_city_id,service_mode) do update
    set checks=excluded.checks,notes=excluded.notes,updated_by=excluded.updated_by,updated_at=now();
  insert into public.service_area_compliance_audit(service_city_id,service_mode,checks,notes,changed_by)
  values(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid());
  return jsonb_build_object('saved',true,'updated_at',now(),'events_appended',8);
end $$;
revoke all on function public.admin_upsert_service_area_compliance(uuid,text,jsonb,text) from public,anon;
grant execute on function public.admin_upsert_service_area_compliance(uuid,text,jsonb,text) to authenticated;

commit;
