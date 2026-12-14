alter table public.trip_safety_reports
 add column if not exists immediate_danger boolean not null default false;

drop function if exists public.submit_trip_safety_report(uuid,text,text);

create or replace function public.submit_trip_safety_report(
 p_booking_id uuid,
 p_category text,
 p_description text,
 p_immediate_danger boolean default false
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
 v_user uuid := auth.uid();
 v_booking public.bookings%rowtype;
 v_reported uuid;
 v_report_id uuid;
begin
 if v_user is null then raise exception 'Sign in to submit a safety report.' using errcode='42501'; end if;
 if exists(select 1 from public.admin_users a where a.user_id=v_user) then
  raise exception 'Administrator accounts cannot use passenger or driver trip actions' using errcode='42501';
 end if;
 if p_category not in ('unsafe_driving','harassment','identity_mismatch','vehicle_condition','payment_dispute','property_damage','accident_or_injury','other') then
  raise exception 'Choose a valid report category.';
 end if;
 if p_description is null or char_length(btrim(p_description))<10 or char_length(btrim(p_description))>2000 then
  raise exception 'Please provide 10 to 2,000 characters describing the issue.';
 end if;
 select * into v_booking from public.bookings where id=p_booking_id for share;
 if not found then raise exception 'Booking not found.'; end if;
 if v_booking.customer_id=v_user then v_reported:=v_booking.driver_id;
 elsif v_booking.driver_id=v_user then v_reported:=v_booking.customer_id;
 else raise exception 'Only passengers and assigned drivers on this booking can report an incident.'; end if;
 if v_reported is null then raise exception 'There is no assigned trip participant to report.'; end if;
 insert into public.trip_safety_reports(booking_id,reporter_id,reported_user_id,category,description,immediate_danger)
 values(p_booking_id,v_user,v_reported,p_category,btrim(p_description),coalesce(p_immediate_danger,false))
 returning id into v_report_id;
 return pg_catalog.jsonb_build_object('report_id',v_report_id,'status','open','immediate_danger',coalesce(p_immediate_danger,false));
end;
$function$;

revoke all on function public.submit_trip_safety_report(uuid,text,text,boolean) from public,anon;
grant execute on function public.submit_trip_safety_report(uuid,text,text,boolean) to authenticated;

create or replace function public.notify_new_trip_safety_report()
returns trigger
language plpgsql
security definer
set search_path=''
as $function$
begin
 insert into public.notifications(user_id,notification_type,title,body,booking_id)
 values(new.reporter_id,'safety_report_received','Safety report received','TIMOVO has received your report. Our team will review it.',new.booking_id);
 insert into public.notifications(user_id,notification_type,title,body,booking_id)
 select a.user_id,
  case when new.immediate_danger then 'urgent_safety_report' else 'new_safety_report' end,
  case when new.immediate_danger then 'URGENT: Immediate danger reported' else 'New safety report' end,
  case when new.immediate_danger
   then 'A trip participant marked this report as immediate danger. Prioritise safety triage. Reference: '||new.id::text
   else 'A new trip safety report requires review. Report reference: '||new.id::text end,
  new.booking_id
 from public.admin_users a;
 return new;
end;
$function$;

revoke all on function public.notify_new_trip_safety_report() from public,anon,authenticated;