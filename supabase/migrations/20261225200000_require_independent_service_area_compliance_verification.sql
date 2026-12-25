-- Require a second, MFA-authenticated administrator to independently verify each
-- city + service-mode compliance review before it can clear the dispatch gate.
alter table public.service_area_compliance
  add column if not exists verified_by uuid references auth.users(id),
  add column if not exists verified_at timestamptz;

create table if not exists public.service_area_compliance_verification_audit (
  id uuid primary key default gen_random_uuid(),
  service_city_id uuid not null references public.service_cities(id) on delete cascade,
  service_mode text not null check(service_mode in ('car_ride','motorcycle_parcel')),
  review_updated_by uuid not null references auth.users(id),
  verified_by uuid not null references auth.users(id),
  checks jsonb not null,
  verified_at timestamptz not null default now(),
  constraint service_area_compliance_verifier_distinct check(review_updated_by<>verified_by)
);
alter table public.service_area_compliance_verification_audit enable row level security;
revoke all on public.service_area_compliance_verification_audit from public,anon,authenticated;

create or replace function private.timovo_clear_service_area_verification_on_change()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
  if tg_op='INSERT' then
    new.verified_by:=null;
    new.verified_at:=null;
  elsif new.checks is distinct from old.checks
     or new.notes is distinct from old.notes
     or new.updated_by is distinct from old.updated_by then
    new.verified_by:=null;
    new.verified_at:=null;
  end if;
  return new;
end;
$$;
revoke all on function private.timovo_clear_service_area_verification_on_change() from public,anon,authenticated;
drop trigger if exists timovo_clear_service_area_verification_on_change on public.service_area_compliance;
create trigger timovo_clear_service_area_verification_on_change
before insert or update on public.service_area_compliance
for each row execute function private.timovo_clear_service_area_verification_on_change();

create or replace function public.admin_verify_service_area_compliance(p_city_id uuid,p_service_mode text)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_review public.service_area_compliance%rowtype; v_key text; v_value jsonb; v_verified_at timestamptz:=now();
begin
  if not private.timovo_session_is_active()
     or coalesce(auth.jwt()->>'aal','aal1')<>'aal2'
     or not exists(select 1 from public.admin_users where user_id=auth.uid()) then
    raise exception 'Active administrator session with MFA is required' using errcode='42501';
  end if;
  if p_city_id is null or p_service_mode is null or p_service_mode not in ('car_ride','motorcycle_parcel') then
    raise exception 'A valid city and service mode are required';
  end if;
  select * into v_review from public.service_area_compliance
  where service_city_id=p_city_id and service_mode=p_service_mode for update;
  if not found then raise exception 'Save the compliance review before requesting independent verification'; end if;
  if v_review.updated_by is null or v_review.updated_by=auth.uid() then
    raise exception 'A different administrator must independently verify this review' using errcode='42501';
  end if;
  foreach v_key in array array['legal_authority','local_permits','insurance_liability','driver_verification','vehicle_roadworthiness','safety_plan','emergency_response','customer_support'] loop
    v_value:=v_review.checks->v_key;
    if v_value is null or jsonb_typeof(v_value)<>'object'
       or v_value->>'status' is null or v_value->>'status' not in ('approved','not_required')
       or char_length(btrim(coalesce(v_value->>'note','')))<10 then
      raise exception 'The review is incomplete or lacks a traceable reference/reason for %',v_key;
    end if;
  end loop;
  update public.service_area_compliance set verified_by=auth.uid(),verified_at=v_verified_at where id=v_review.id;
  insert into public.service_area_compliance_verification_audit(service_city_id,service_mode,review_updated_by,verified_by,checks,verified_at)
  values(p_city_id,p_service_mode,v_review.updated_by,auth.uid(),v_review.checks,v_verified_at);
  return jsonb_build_object('verified',true,'verified_at',v_verified_at);
end;
$$;
revoke all on function public.admin_verify_service_area_compliance(uuid,text) from public,anon;
grant execute on function public.admin_verify_service_area_compliance(uuid,text) to authenticated;

create or replace function private.timovo_service_area_compliance_snapshot(p_city_id uuid,p_service_mode text)
returns jsonb language sql stable security definer set search_path=''
as $$
  with required(key) as (
    select unnest(array['legal_authority','local_permits','insurance_liability','driver_verification','vehicle_roadworthiness','safety_plan','emergency_response','customer_support']::text[])
  ), current_row as (
    select s.checks,s.updated_at,s.verified_by,s.verified_at from public.service_area_compliance s
    where s.service_city_id=p_city_id and s.service_mode=p_service_mode
  ), evaluated as (
    select r.key,coalesce((c.checks->r.key->>'status') in ('approved','not_required')
      and char_length(btrim(coalesce(c.checks->r.key->>'note','')))>=10,false) as complete
    from required r left join current_row c on true
  )
  select jsonb_build_object(
    'ready',coalesce(bool_and(e.complete),false)
      and coalesce((select verified_by is not null and verified_at>=updated_at from current_row),false),
    'missing_checks',coalesce(jsonb_agg(e.key order by e.key) filter(where not e.complete),'[]'::jsonb)
      || case when coalesce((select verified_by is not null and verified_at>=updated_at from current_row),false)
        then '[]'::jsonb else '["independent_verification"]'::jsonb end,
    'updated_at',(select updated_at from current_row),
    'independently_verified',coalesce((select verified_by is not null and verified_at>=updated_at from current_row),false),
    'verified_at',(select verified_at from current_row)
  ) from evaluated e;
$$;
revoke all on function private.timovo_service_area_compliance_snapshot(uuid,text) from public,anon,authenticated;

create or replace function public.admin_list_service_area_compliance()
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_result jsonb;
begin
  if not private.timovo_session_is_active()
     or coalesce(auth.jwt()->>'aal','aal1')<>'aal2'
     or not exists(select 1 from public.admin_users where user_id=auth.uid()) then
    raise exception 'Active administrator session with MFA is required' using errcode='42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'city_id',c.id,'city',c.city,'state',c.state,'is_active',c.is_active,
    'service_mode',m.mode,'checks',coalesce(s.checks,'{}'::jsonb),'notes',coalesce(s.notes,''),
    'updated_at',s.updated_at,'updated_by',s.updated_by,'verified_by',s.verified_by,'verified_at',s.verified_at
  ) order by c.state,c.city,m.mode),'[]'::jsonb)
  into v_result from public.service_cities c
  cross join (values('car_ride'::text),('motorcycle_parcel'::text)) m(mode)
  left join public.service_area_compliance s on s.service_city_id=c.id and s.service_mode=m.mode
  where c.country='Nigeria';
  return v_result;
end;
$$;
revoke all on function public.admin_list_service_area_compliance() from public,anon;
grant execute on function public.admin_list_service_area_compliance() to authenticated;
