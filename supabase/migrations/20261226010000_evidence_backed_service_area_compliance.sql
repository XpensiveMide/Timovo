-- Evidence-backed service-area compliance lifecycle.
-- Existing rows remain fail-closed until each approved check is re-reviewed with structured evidence.
create table if not exists public.service_area_compliance_events (
  id uuid primary key default gen_random_uuid(),
  service_city_id uuid not null references public.service_cities(id) on delete restrict,
  service_mode text not null check (service_mode in ('car_ride','motorcycle_parcel')),
  check_key text not null check (check_key in (
    'legal_authority','local_permits','insurance_liability','driver_verification',
    'vehicle_roadworthiness','safety_plan','emergency_response','customer_support'
  )),
  prior_status text,
  new_status text not null check (new_status in ('pending','approved','not_required','rejected','suspended','revoked')),
  event_type text not null check (event_type in ('reviewed','approved','rejected','suspended','revoked','renewed')),
  evidence_snapshot jsonb not null default '{}'::jsonb,
  reason text not null default '',
  actor_id uuid not null references auth.users(id),
  occurred_at timestamptz not null default now()
);
create index if not exists service_area_compliance_events_lookup_idx
  on public.service_area_compliance_events(service_city_id,service_mode,check_key,occurred_at desc);
alter table public.service_area_compliance_events enable row level security;
revoke all on public.service_area_compliance_events from public,anon,authenticated;

-- Append-only: no application role can mutate the history table directly.
create or replace function private.timovo_reject_compliance_event_mutation()
returns trigger language plpgsql security definer set search_path=''
as $$ begin raise exception 'Compliance verification history is append-only'; end $$;
revoke all on function private.timovo_reject_compliance_event_mutation() from public,anon,authenticated;
drop trigger if exists service_area_compliance_events_immutable on public.service_area_compliance_events;
create trigger service_area_compliance_events_immutable
before update or delete on public.service_area_compliance_events
for each row execute function private.timovo_reject_compliance_event_mutation();

-- An approved item must have a traceable issuer, reference, private evidence object key,
-- effective date and unexpired date. not_required remains an explicitly justified exception.
create or replace function private.timovo_compliance_check_is_current(p_check jsonb)
returns boolean language plpgsql stable set search_path=''
as $$
declare
  v_status text;
  v_effective timestamptz;
  v_expires timestamptz;
begin
  v_status:=p_check->>'status';
  if v_status='not_required' then
    return char_length(btrim(coalesce(p_check->>'note','')))>=10;
  end if;
  if v_status<>'approved' then return false; end if;
  if char_length(btrim(coalesce(p_check->>'note','')))<10
     or char_length(btrim(coalesce(p_check->>'issuer','')))<2
     or char_length(btrim(coalesce(p_check->>'reference','')))<3
     or char_length(btrim(coalesce(p_check->>'evidence_object_key','')))<3
     or coalesce(p_check->>'effective_at','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T'
     or coalesce(p_check->>'expires_at','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T' then
    return false;
  end if;
  begin
    v_effective:=(p_check->>'effective_at')::timestamptz;
    v_expires:=(p_check->>'expires_at')::timestamptz;
  exception when others then
    return false;
  end;
  return v_effective<=now() and v_expires>now() and v_expires>v_effective;
end $$;
revoke all on function private.timovo_compliance_check_is_current(jsonb) from public,anon,authenticated;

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
      coalesce(private.timovo_compliance_check_is_current(c.checks->r.key),false) as complete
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
    if v_check is null or jsonb_typeof(v_check)<>'object' then
      raise exception 'Missing compliance check: %',v_key;
    end if;
    v_status:=v_check->>'status';
    if v_status is null or v_status not in ('pending','approved','not_required','rejected','suspended','revoked') then
      raise exception 'Invalid status for %',v_key;
    end if;
    if v_status in ('approved','not_required','rejected','suspended','revoked')
       and char_length(btrim(coalesce(v_check->>'note','')))<10 then
      raise exception 'A documented reason is required for %',v_key;
    end if;
    if v_status='approved' and not private.timovo_compliance_check_is_current(v_check) then
      raise exception 'Approved check % requires issuer, reference, evidence object key, valid effective date and future expiry date',v_key;
    end if;

    v_prior_status:=v_prior->v_key->>'status';
    v_event:=case
      when v_status='approved' and v_prior_status='approved' then 'renewed'
      when v_status='approved' then 'approved'
      when v_status='rejected' then 'rejected'
      when v_status='suspended' then 'suspended'
      when v_status='revoked' then 'revoked'
      else 'reviewed'
    end;
    insert into public.service_area_compliance_events(
      service_city_id,service_mode,check_key,prior_status,new_status,event_type,
      evidence_snapshot,reason,actor_id
    ) values (
      p_city_id,p_service_mode,v_key,v_prior_status,v_status,v_event,
      coalesce(v_check,'{}'::jsonb),coalesce(v_check->>'note',''),auth.uid()
    );
  end loop;

  insert into public.service_area_compliance(
    service_city_id,service_mode,checks,notes,updated_by,updated_at
  ) values(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid(),now())
  on conflict(service_city_id,service_mode) do update
    set checks=excluded.checks,notes=excluded.notes,updated_by=excluded.updated_by,updated_at=now();

  insert into public.service_area_compliance_audit(
    service_city_id,service_mode,checks,notes,changed_by
  ) values(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid());

  return jsonb_build_object('saved',true,'updated_at',now(),'events_appended',8);
end $$;
revoke all on function public.admin_upsert_service_area_compliance(uuid,text,jsonb,text) from public,anon;
grant execute on function public.admin_upsert_service_area_compliance(uuid,text,jsonb,text) to authenticated;
