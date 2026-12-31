-- Require a private, reviewed source document for every approved or formally exempt
-- city/service compliance check. An administrator's note is not documentary evidence.
begin;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values(
 'service-area-compliance-evidence',
 'service-area-compliance-evidence',
 false,
 15728640,
 array['application/pdf','image/jpeg','image/png']
)
on conflict(id) do update set
 public=false,
 file_size_limit=15728640,
 allowed_mime_types=excluded.allowed_mime_types;

drop policy if exists timovo_admin_upload_service_area_evidence on storage.objects;
create policy timovo_admin_upload_service_area_evidence
on storage.objects for insert to authenticated
with check (
 bucket_id='service-area-compliance-evidence'
 and private.timovo_session_is_active()
 and coalesce((auth.jwt()->>'aal'),'aal1')='aal2'
 and exists(select 1 from public.admin_users a where a.user_id=auth.uid())
);

drop policy if exists timovo_admin_read_service_area_evidence on storage.objects;
create policy timovo_admin_read_service_area_evidence
on storage.objects for select to authenticated
using (
 bucket_id='service-area-compliance-evidence'
 and private.timovo_session_is_active()
 and coalesce((auth.jwt()->>'aal'),'aal1')='aal2'
 and exists(select 1 from public.admin_users a where a.user_id=auth.uid())
);

create table if not exists public.service_area_compliance_evidence (
 id uuid primary key default gen_random_uuid(),
 service_city_id uuid not null references public.service_cities(id) on delete restrict,
 service_mode text not null check(service_mode in ('car_ride','motorcycle_parcel')),
 check_key text not null check(check_key in (
  'legal_authority','local_permits','insurance_liability','driver_verification',
  'vehicle_roadworthiness','safety_plan','emergency_response','customer_support'
 )),
 storage_object_id uuid not null unique references storage.objects(id) on delete restrict,
 document_title text not null check(char_length(btrim(document_title)) between 3 and 160),
 issuing_authority text not null check(char_length(btrim(issuing_authority)) between 2 and 160),
 reference_number text,
 issued_at date,
 valid_until date,
 review_status text not null default 'pending' check(review_status in ('pending','verified','rejected')),
 uploaded_by uuid not null references auth.users(id),
 uploaded_at timestamptz not null default now(),
 reviewed_by uuid references auth.users(id),
 reviewed_at timestamptz,
 review_note text not null default '',
 constraint service_area_evidence_review_fields check(
  (review_status='pending' and reviewed_by is null and reviewed_at is null)
  or (review_status in ('verified','rejected') and reviewed_by is not null and reviewed_at is not null)
 ),
 constraint service_area_evidence_separation_of_duties check(
  review_status='pending' or reviewed_by<>uploaded_by
 )
);

create index if not exists service_area_compliance_evidence_lookup_idx
on public.service_area_compliance_evidence(service_city_id,service_mode,check_key,review_status,valid_until);

alter table public.service_area_compliance_evidence enable row level security;
revoke all on public.service_area_compliance_evidence from public,anon,authenticated;

create or replace function public.admin_register_service_area_compliance_evidence(
 p_city_id uuid,p_service_mode text,p_check_key text,p_object_name text,p_document_title text,p_issuing_authority text,p_reference_number text,
 p_issued_at date,p_valid_until date
) returns jsonb language plpgsql security definer set search_path='' as $$
declare v_object storage.objects%rowtype; v_id uuid;
begin
 if not private.timovo_session_is_active()
    or coalesce((auth.jwt()->>'aal'),'aal1')<>'aal2'
    or not exists(select 1 from public.admin_users where user_id=auth.uid()) then
  raise exception 'Active administrator session with MFA is required' using errcode='42501';
 end if;
 if p_service_mode not in ('car_ride','motorcycle_parcel')
    or p_check_key not in ('legal_authority','local_permits','insurance_liability','driver_verification','vehicle_roadworthiness','safety_plan','emergency_response','customer_support')
    or not exists(select 1 from public.service_cities where id=p_city_id and country='Nigeria') then
  raise exception 'Invalid city, service or compliance category';
 end if;
 if p_document_title is null or char_length(btrim(p_document_title)) not between 3 and 160
    or p_issuing_authority is null or char_length(btrim(p_issuing_authority)) not between 2 and 160 then
  raise exception 'Document title and issuing authority are required';
 end if;
 if p_issued_at is not null and p_issued_at > (now() at time zone 'Africa/Lagos')::date then
  raise exception 'Evidence issue date cannot be in the future';
 end if;
 if p_issued_at is not null and p_valid_until is not null and p_issued_at > p_valid_until then
  raise exception 'Evidence expiry cannot precede its issue date';
 end if;
 if p_valid_until is not null and p_valid_until < (now() at time zone 'Africa/Lagos')::date then
  raise exception 'Expired evidence cannot be registered as current evidence';
 end if;
 select * into v_object from storage.objects
 where name=p_object_name and bucket_id='service-area-compliance-evidence' and owner::text=auth.uid()::text;
 if not found then raise exception 'Uploaded private evidence file was not found'; end if;
 if lower(coalesce(v_object.metadata->>'mimetype','')) not in ('application/pdf','image/jpeg','image/png') then
  raise exception 'Evidence must be a PDF, JPEG or PNG file';
 end if;
 insert into public.service_area_compliance_evidence(
  service_city_id,service_mode,check_key,storage_object_id,document_title,
  issuing_authority,reference_number,issued_at,valid_until,uploaded_by
 ) values(
  p_city_id,p_service_mode,p_check_key,v_object.id,btrim(p_document_title),
  btrim(p_issuing_authority),nullif(btrim(p_reference_number),''),p_issued_at,p_valid_until,auth.uid()
 ) returning id into v_id;
 return jsonb_build_object('evidence_id',v_id,'review_status','pending');
end;
$$;
revoke all on function public.admin_register_service_area_compliance_evidence(uuid,text,text,text,text,text,text,date,date) from public,anon,authenticated;
grant execute on function public.admin_register_service_area_compliance_evidence(uuid,text,text,text,text,text,text,date,date) to authenticated;

create or replace function public.admin_review_service_area_compliance_evidence(
 p_evidence_id uuid,p_decision text,p_review_note text
) returns jsonb language plpgsql security definer set search_path='' as $$
declare v_evidence public.service_area_compliance_evidence%rowtype;
begin
 if not private.timovo_session_is_active()
    or coalesce((auth.jwt()->>'aal'),'aal1')<>'aal2'
    or not exists(select 1 from public.admin_users where user_id=auth.uid()) then
  raise exception 'Active administrator session with MFA is required' using errcode='42501';
 end if;
 if p_decision not in ('verified','rejected') then raise exception 'Invalid evidence review decision'; end if;
 if char_length(btrim(coalesce(p_review_note,'')))<10 or char_length(p_review_note)>1000 then
  raise exception 'Provide a review note between 10 and 1,000 characters';
 end if;
 select * into v_evidence from public.service_area_compliance_evidence where id=p_evidence_id for update;
 if not found then raise exception 'Evidence record not found'; end if;
 if v_evidence.uploaded_by=auth.uid() then raise exception 'Evidence uploader cannot verify or reject their own document'; end if;
 if v_evidence.review_status<>'pending' then raise exception 'Evidence has already been reviewed'; end if;
 if p_decision='verified' and v_evidence.valid_until is not null
    and v_evidence.valid_until < (now() at time zone 'Africa/Lagos')::date then
  raise exception 'Expired evidence cannot be verified';
 end if;
 update public.service_area_compliance_evidence
 set review_status=p_decision,reviewed_by=auth.uid(),reviewed_at=now(),review_note=btrim(p_review_note)
 where id=p_evidence_id;
 return jsonb_build_object('evidence_id',p_evidence_id,'review_status',p_decision);
end;
$$;
revoke all on function public.admin_review_service_area_compliance_evidence(uuid,text,text) from public,anon;
grant execute on function public.admin_review_service_area_compliance_evidence(uuid,text,text) to authenticated;


create or replace function public.admin_list_service_area_compliance_evidence(p_city_id uuid,p_service_mode text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_result jsonb;
begin
 if not private.timovo_session_is_active()
    or coalesce((auth.jwt()->>'aal'),'aal1')<>'aal2'
    or not exists(select 1 from public.admin_users where user_id=auth.uid()) then
  raise exception 'Active administrator session with MFA is required' using errcode='42501';
 end if;
 if p_service_mode not in ('car_ride','motorcycle_parcel')
    or not exists(select 1 from public.service_cities where id=p_city_id and country='Nigeria') then
  raise exception 'Invalid city or service';
 end if;
 select coalesce(jsonb_agg(jsonb_build_object(
  'id',e.id,'check_key',e.check_key,'document_title',e.document_title,
  'issuing_authority',e.issuing_authority,'reference_number',e.reference_number,
  'issued_at',e.issued_at,'valid_until',e.valid_until,'review_status',e.review_status,
  'uploaded_by',e.uploaded_by,'uploaded_at',e.uploaded_at,
  'reviewed_by',e.reviewed_by,'reviewed_at',e.reviewed_at,'review_note',e.review_note,
  'object_name',o.name
 ) order by e.uploaded_at desc),'[]'::jsonb)
 into v_result
 from public.service_area_compliance_evidence e
 join storage.objects o on o.id=e.storage_object_id
 where e.service_city_id=p_city_id and e.service_mode=p_service_mode;
 return v_result;
end;
$$;
revoke all on function public.admin_list_service_area_compliance_evidence(uuid,text) from public,anon;
grant execute on function public.admin_list_service_area_compliance_evidence(uuid,text) to authenticated;

create or replace function private.timovo_service_area_compliance_snapshot(
 p_city_id uuid,p_service_mode text
) returns jsonb language sql stable security definer set search_path='' as $$
 with required(key) as (
  select unnest(array['legal_authority','local_permits','insurance_liability','driver_verification',
   'vehicle_roadworthiness','safety_plan','emergency_response','customer_support']::text[])
 ), current_row as (
  select s.checks,s.updated_at from public.service_area_compliance s
  where s.service_city_id=p_city_id and s.service_mode=p_service_mode
 ), evaluated as (
  select r.key,
   coalesce(
    ((c.checks->r.key->>'status')='approved'
     or ((c.checks->r.key->>'status')='not_required'
      and r.key in ('legal_authority','local_permits')
      and p_service_mode<>'motorcycle_parcel'))
    and char_length(btrim(coalesce(c.checks->r.key->>'note','')))>=10
    and exists(
     select 1 from public.service_area_compliance_evidence e
     where e.id::text=(c.checks->r.key->>'evidence_id')
       and e.service_city_id=p_city_id
       and e.service_mode=p_service_mode
       and e.check_key=r.key
       and e.review_status='verified'
       and (e.valid_until is null or e.valid_until >= (now() at time zone 'Africa/Lagos')::date)
       and (r.key not in ('insurance_liability','vehicle_roadworthiness') or (
        e.valid_until is not null
        and c.checks->r.key->>'valid_until' ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
        and c.checks->r.key->>'valid_until' >= to_char((now() at time zone 'Africa/Lagos')::date,'YYYY-MM-DD')
        and c.checks->r.key->>'valid_until' <= e.valid_until::text
       ))
    ),
    false
   ) as complete
  from required r left join current_row c on true
 )
 select jsonb_build_object('ready',coalesce(bool_and(e.complete),false),
  'missing_checks',coalesce(jsonb_agg(e.key order by e.key) filter(where not e.complete),'[]'::jsonb),
  'updated_at',(select updated_at from current_row))
 from evaluated e;
$$;
revoke all on function private.timovo_service_area_compliance_snapshot(uuid,text) from public,anon,authenticated;

create or replace function public.admin_upsert_service_area_compliance(
 p_city_id uuid,p_service_mode text,p_checks jsonb,p_notes text
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 v_key text; v_value jsonb; v_status text; v_expiry_text text; v_expiry date; v_evidence public.service_area_compliance_evidence%rowtype;
begin
 if not private.timovo_session_is_active()
    or coalesce((auth.jwt()->>'aal'),'aal1')<>'aal2'
    or not exists(select 1 from public.admin_users where user_id=auth.uid()) then
  raise exception 'Active administrator session with MFA is required' using errcode='42501';
 end if;
 if p_service_mode is null or p_service_mode not in ('car_ride','motorcycle_parcel') then raise exception 'Invalid service mode'; end if;
 if p_city_id is null or not exists(select 1 from public.service_cities where id=p_city_id and country='Nigeria') then raise exception 'Unknown Nigerian service area'; end if;
 if p_checks is null or jsonb_typeof(p_checks)<>'object' or (select count(*) from jsonb_object_keys(p_checks))<>8 then raise exception 'All eight compliance checks are required'; end if;
 foreach v_key in array array['legal_authority','local_permits','insurance_liability','driver_verification','vehicle_roadworthiness','safety_plan','emergency_response','customer_support'] loop
  v_value:=p_checks->v_key; if v_value is null or jsonb_typeof(v_value)<>'object' then raise exception 'Missing compliance check: %',v_key; end if;
  v_status:=v_value->>'status'; if v_status is null or v_status not in ('pending','approved','not_required','rejected') then raise exception 'Invalid status for %',v_key; end if;
  if v_status='not_required' and (v_key not in ('legal_authority','local_permits') or p_service_mode='motorcycle_parcel') then raise exception 'This compliance category cannot be waived for this service'; end if;
  if v_status in ('approved','not_required') then
   if char_length(btrim(coalesce(v_value->>'note','')))<10 then raise exception 'A documented review note is required for %',v_key; end if;
   if coalesce(v_value->>'evidence_id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$' then raise exception 'Verified documentary evidence is required for %',v_key; end if;
   select * into v_evidence from public.service_area_compliance_evidence e
   where e.id=(v_value->>'evidence_id')::uuid and e.service_city_id=p_city_id and e.service_mode=p_service_mode
    and e.check_key=v_key and e.review_status='verified'
    and (e.valid_until is null or e.valid_until >= (now() at time zone 'Africa/Lagos')::date);
   if not found then raise exception 'Evidence for % must be verified, current and linked to this city and service',v_key; end if;
   if p_service_mode='motorcycle_parcel' and v_key in ('legal_authority','local_permits') and v_status<>'approved' then raise exception 'Motorcycle parcel legal authority and local permits require explicit approval'; end if;
  end if;
  if v_status='approved' then
   v_expiry_text:=nullif(btrim(v_value->>'valid_until'),'');
   if v_key in ('insurance_liability','vehicle_roadworthiness') and (v_expiry_text is null or v_evidence.valid_until is null) then raise exception 'A valid expiry date on both the compliance record and uploaded evidence is required for approved %',v_key; end if;
   if v_expiry_text is not null then
    if v_expiry_text !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' then raise exception 'Expiry date for % must use YYYY-MM-DD',v_key; end if;
    begin v_expiry:=v_expiry_text::date; exception when datetime_field_overflow or invalid_datetime_format then raise exception 'Expiry date for % is invalid',v_key; end;
    if v_expiry < (now() at time zone 'Africa/Lagos')::date then raise exception 'Approved evidence for % has already expired',v_key; end if;
    if v_evidence.valid_until is not null and v_expiry > v_evidence.valid_until then raise exception 'Compliance expiry cannot extend beyond the uploaded evidence expiry for %',v_key; end if;
   end if;
  end if;
 end loop;
 if char_length(coalesce(p_notes,''))>3000 then raise exception 'Notes are too long'; end if;
 insert into public.service_area_compliance(service_city_id,service_mode,checks,notes,updated_by,updated_at)
 values(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid(),now())
 on conflict(service_city_id,service_mode) do update set checks=excluded.checks,notes=excluded.notes,updated_by=excluded.updated_by,updated_at=now();
 insert into public.service_area_compliance_audit(service_city_id,service_mode,checks,notes,changed_by)
 values(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid());
 return jsonb_build_object('saved',true,'updated_at',now());
end;
$$;
revoke all on function public.admin_upsert_service_area_compliance(uuid,text,jsonb,text) from public,anon;
grant execute on function public.admin_upsert_service_area_compliance(uuid,text,jsonb,text) to authenticated;

commit;

        and c.checks->r.key->>'valid_until' >= to_char((now() at time zone 'Africa/Lagos')::date,'YYYY-MM-DD')
        and c.checks->r.key->>'valid_until' <= e.valid_until::text
       ))
    ),
    false
   ) as complete
  from required r left join current_row c on true
 )
 select jsonb_build_object('ready',coalesce(bool_and(e.complete),false),
  'missing_checks',coalesce(jsonb_agg(e.key order by e.key) filter(where not e.complete),'[]'::jsonb),
  'updated_at',(select updated_at from current_row))
 from evaluated e;
$$;
revoke all on function private.timovo_service_area_compliance_snapshot(uuid,text) from public,anon,authenticated;

create or replace function public.admin_upsert_service_area_compliance(
 p_city_id uuid,p_service_mode text,p_checks jsonb,p_notes text
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 v_key text; v_value jsonb; v_status text; v_expiry_text text; v_expiry date; v_evidence public.service_area_compliance_evidence%rowtype;
begin
 if not private.timovo_session_is_active()
    or coalesce((auth.jwt()->>'aal'),'aal1')<>'aal2'
    or not exists(select 1 from public.admin_users where user_id=auth.uid()) then
  raise exception 'Active administrator session with MFA is required' using errcode='42501';
 end if;
 if p_service_mode is null or p_service_mode not in ('car_ride','motorcycle_parcel') then raise exception 'Invalid service mode'; end if;
 if p_city_id is null or not exists(select 1 from public.service_cities where id=p_city_id and country='Nigeria') then raise exception 'Unknown Nigerian service area'; end if;
 if p_checks is null or jsonb_typeof(p_checks)<>'object' or (select count(*) from jsonb_object_keys(p_checks))<>8 then raise exception 'All eight compliance checks are required'; end if;
 foreach v_key in array array['legal_authority','local_permits','insurance_liability','driver_verification','vehicle_roadworthiness','safety_plan','emergency_response','customer_support'] loop
  v_value:=p_checks->v_key; if v_value is null or jsonb_typeof(v_value)<>'object' then raise exception 'Missing compliance check: %',v_key; end if;
  v_status:=v_value->>'status'; if v_status is null or v_status not in ('pending','approved','not_required','rejected') then raise exception 'Invalid status for %',v_key; end if;
  if v_status='not_required' and (v_key not in ('legal_authority','local_permits') or p_service_mode='motorcycle_parcel') then raise exception 'This compliance category cannot be waived for this service'; end if;
  if v_status in ('approved','not_required') then
   if char_length(btrim(coalesce(v_value->>'note','')))<10 then raise exception 'A documented review note is required for %',v_key; end if;
   if coalesce(v_value->>'evidence_id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$' then raise exception 'Verified documentary evidence is required for %',v_key; end if;
   select * into v_evidence from public.service_area_compliance_evidence e
   where e.id=(v_value->>'evidence_id')::uuid and e.service_city_id=p_city_id and e.service_mode=p_service_mode
    and e.check_key=v_key and e.review_status='verified'
    and (e.valid_until is null or e.valid_until >= (now() at time zone 'Africa/Lagos')::date);
   if not found then raise exception 'Evidence for % must be verified, current and linked to this city and service',v_key; end if;
   if p_service_mode='motorcycle_parcel' and v_key in ('legal_authority','local_permits') and v_status<>'approved' then raise exception 'Motorcycle parcel legal authority and local permits require explicit approval'; end if;
  end if;
  if v_status='approved' then
   v_expiry_text:=nullif(btrim(v_value->>'valid_until'),'');
   if v_key in ('insurance_liability','vehicle_roadworthiness') and (v_expiry_text is null or v_evidence.valid_until is null) then raise exception 'A valid expiry date on both the compliance record and uploaded evidence is required for approved %',v_key; end if;
   if v_expiry_text is not null then
    if v_expiry_text !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' then raise exception 'Expiry date for % must use YYYY-MM-DD',v_key; end if;
    begin v_expiry:=v_expiry_text::date; exception when datetime_field_overflow or invalid_datetime_format then raise exception 'Expiry date for % is invalid',v_key; end;
    if v_expiry < (now() at time zone 'Africa/Lagos')::date then raise exception 'Approved evidence for % has already expired',v_key; end if;
    if v_evidence.valid_until is not null and v_expiry > v_evidence.valid_until then raise exception 'Compliance expiry cannot extend beyond the uploaded evidence expiry for %',v_key; end if;
   end if;
  end if;
 end loop;
 if char_length(coalesce(p_notes,''))>3000 then raise exception 'Notes are too long'; end if;
 insert into public.service_area_compliance(service_city_id,service_mode,checks,notes,updated_by,updated_at)
 values(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid(),now())
 on conflict(service_city_id,service_mode) do update set checks=excluded.checks,notes=excluded.notes,updated_by=excluded.updated_by,updated_at=now();
 insert into public.service_area_compliance_audit(service_city_id,service_mode,checks,notes,changed_by)
 values(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid());
 return jsonb_build_object('saved',true,'updated_at',now());
end;
$$;
revoke all on function public.admin_upsert_service_area_compliance(uuid,text,jsonb,text) from public,anon;
grant execute on function public.admin_upsert_service_area_compliance(uuid,text,jsonb,text) to authenticated;

commit;
