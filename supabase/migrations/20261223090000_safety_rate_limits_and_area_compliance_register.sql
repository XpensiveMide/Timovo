create index if not exists trip_safety_reports_reporter_created_idx on public.trip_safety_reports(reporter_id,created_at desc);
create or replace function public.submit_trip_safety_report(p_booking_id uuid,p_category text,p_description text,p_immediate_danger boolean default false)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_booking public.bookings%rowtype; v_reported uuid; v_report_id uuid; v_recent_count integer;
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501'; end if;
 if v_user is null then raise exception 'Sign in to submit a safety report.' using errcode='42501'; end if;
 if exists(select 1 from public.admin_users a where a.user_id=v_user) then raise exception 'Administrator accounts cannot use passenger or driver trip actions' using errcode='42501'; end if;
 if p_category not in ('unsafe_driving','harassment','identity_mismatch','vehicle_condition','payment_dispute','property_damage','accident_or_injury','other') then raise exception 'Choose a valid report category.'; end if;
 if p_description is null or char_length(btrim(p_description))<10 or char_length(btrim(p_description))>2000 then raise exception 'Please provide 10 to 2,000 characters describing the issue.'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user::text,0));
 select count(*) into v_recent_count from public.trip_safety_reports where reporter_id=v_user and created_at>now()-interval '1 hour';
 if v_recent_count>=5 then raise exception 'For safety and abuse prevention, you can submit up to five trip reports per hour. If anyone is in immediate danger, call 112 now.' using errcode='P0001'; end if;
 select * into v_booking from public.bookings where id=p_booking_id for share;
 if not found then raise exception 'Booking not found.'; end if;
 if v_booking.customer_id=v_user then v_reported:=v_booking.driver_id; elsif v_booking.driver_id=v_user then v_reported:=v_booking.customer_id; else raise exception 'Only passengers and assigned drivers on this booking can report an incident.' using errcode='42501'; end if;
 if v_reported is null then raise exception 'There is no assigned trip participant to report.'; end if;
 insert into public.trip_safety_reports(booking_id,reporter_id,reported_user_id,category,description,immediate_danger) values(p_booking_id,v_user,v_reported,p_category,btrim(p_description),coalesce(p_immediate_danger,false)) returning id into v_report_id;
 return pg_catalog.jsonb_build_object('report_id',v_report_id,'status','open','immediate_danger',coalesce(p_immediate_danger,false));
end $$;
revoke all on function public.submit_trip_safety_report(uuid,text,text,boolean) from public,anon;
grant execute on function public.submit_trip_safety_report(uuid,text,text,boolean) to authenticated;
create table if not exists public.service_area_compliance (
 id uuid primary key default gen_random_uuid(), service_city_id uuid not null references public.service_cities(id) on delete cascade,
 service_mode text not null check(service_mode in ('car_ride','motorcycle_parcel')),
 checks jsonb not null default '{}'::jsonb check(jsonb_typeof(checks)='object'), notes text not null default '',
 updated_by uuid references auth.users(id), updated_at timestamptz not null default now(), unique(service_city_id,service_mode)
);
create table if not exists public.service_area_compliance_audit (
 id uuid primary key default gen_random_uuid(), service_city_id uuid not null references public.service_cities(id) on delete cascade,
 service_mode text not null check(service_mode in ('car_ride','motorcycle_parcel')), checks jsonb not null, notes text not null,
 changed_by uuid not null references auth.users(id), changed_at timestamptz not null default now()
);
alter table public.service_area_compliance enable row level security;
alter table public.service_area_compliance_audit enable row level security;
revoke all on public.service_area_compliance,public.service_area_compliance_audit from public,anon,authenticated;
create or replace function public.admin_list_service_area_compliance()
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_result jsonb;
begin
 if not private.timovo_session_is_active() or coalesce((auth.jwt()->>'aal'),'aal1')<>'aal2' or not exists(select 1 from public.admin_users where user_id=auth.uid()) then raise exception 'Active administrator session with MFA is required' using errcode='42501'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('city_id',c.id,'city',c.city,'state',c.state,'is_active',c.is_active,'service_mode',m.mode,'checks',coalesce(s.checks,'{}'::jsonb),'notes',coalesce(s.notes,''),'updated_at',s.updated_at) order by c.state,c.city,m.mode),'[]'::jsonb)
 into v_result from public.service_cities c cross join (values('car_ride'::text),('motorcycle_parcel'::text)) m(mode)
 left join public.service_area_compliance s on s.service_city_id=c.id and s.service_mode=m.mode where c.country='Nigeria';
 return v_result;
end $$;
create or replace function public.admin_upsert_service_area_compliance(p_city_id uuid,p_service_mode text,p_checks jsonb,p_notes text)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_key text; v_value jsonb; v_status text;
begin
 if not private.timovo_session_is_active() or coalesce((auth.jwt()->>'aal'),'aal1')<>'aal2' or not exists(select 1 from public.admin_users where user_id=auth.uid()) then raise exception 'Active administrator session with MFA is required' using errcode='42501'; end if;
 if p_service_mode not in ('car_ride','motorcycle_parcel') then raise exception 'Invalid service mode'; end if;
 if not exists(select 1 from public.service_cities where id=p_city_id and country='Nigeria') then raise exception 'Unknown Nigerian service area'; end if;
 if jsonb_typeof(p_checks)<>'object' or (select count(*) from jsonb_object_keys(p_checks))<>8 then raise exception 'All eight compliance checks are required'; end if;
 foreach v_key in array array['legal_authority','local_permits','insurance_liability','driver_verification','vehicle_roadworthiness','safety_plan','emergency_response','customer_support'] loop
  v_value:=p_checks->v_key;
  if v_value is null or jsonb_typeof(v_value)<>'object' then raise exception 'Missing compliance check: %',v_key; end if;
  v_status:=v_value->>'status';
  if v_status not in ('pending','approved','not_required','rejected') then raise exception 'Invalid status for %',v_key; end if;
  if v_status in ('approved','not_required') and char_length(btrim(coalesce(v_value->>'note',''))) < 10 then raise exception 'Evidence or reason of at least 10 characters is required for %',v_key; end if;
 end loop;
 if char_length(coalesce(p_notes,''))>3000 then raise exception 'Notes are too long'; end if;
 insert into public.service_area_compliance(service_city_id,service_mode,checks,notes,updated_by,updated_at) values(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid(),now())
 on conflict(service_city_id,service_mode) do update set checks=excluded.checks,notes=excluded.notes,updated_by=excluded.updated_by,updated_at=now();
 insert into public.service_area_compliance_audit(service_city_id,service_mode,checks,notes,changed_by) values(p_city_id,p_service_mode,p_checks,coalesce(p_notes,''),auth.uid());
 return jsonb_build_object('saved',true,'updated_at',now());
end $$;
revoke all on function public.admin_list_service_area_compliance() from public,anon;
grant execute on function public.admin_list_service_area_compliance() to authenticated;
revoke all on function public.admin_upsert_service_area_compliance(uuid,text,jsonb,text) from public,anon;
grant execute on function public.admin_upsert_service_area_compliance(uuid,text,jsonb,text) to authenticated;