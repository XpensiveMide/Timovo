create table if not exists public.trip_safety_reports (
 id uuid primary key default gen_random_uuid(),
 booking_id uuid not null references public.bookings(id) on delete cascade,
 reporter_id uuid not null references auth.users(id) on delete cascade,
 reported_user_id uuid not null references auth.users(id) on delete cascade,
 category text not null check (category in ('unsafe_driving','harassment','identity_mismatch','vehicle_condition','payment_dispute','property_damage','other')),
 description text not null check (char_length(btrim(description)) between 10 and 2000),
 status text not null default 'open' check (status in ('open','under_review','resolved','dismissed')),
 admin_note text,
 created_at timestamptz not null default now(),
 reviewed_at timestamptz,
 reviewed_by uuid references auth.users(id) on delete set null
);
create index if not exists trip_safety_reports_created_idx on public.trip_safety_reports(created_at desc);
create index if not exists trip_safety_reports_booking_idx on public.trip_safety_reports(booking_id);
alter table public.trip_safety_reports enable row level security;
drop policy if exists "Reporters view own safety reports" on public.trip_safety_reports;
create policy "Reporters view own safety reports" on public.trip_safety_reports for select to authenticated using(reporter_id=(select auth.uid()));
drop policy if exists "Admins view safety reports" on public.trip_safety_reports;
create policy "Admins view safety reports" on public.trip_safety_reports for select to authenticated using(exists(select 1 from public.admin_users a where a.user_id=(select auth.uid())));
grant select on public.trip_safety_reports to authenticated;
revoke all on public.trip_safety_reports from anon;
create or replace function public.submit_trip_safety_report(p_booking_id uuid,p_category text,p_description text)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
 v_user uuid:=auth.uid();
 v_booking public.bookings%rowtype;
 v_reported uuid;
 v_report_id uuid;
begin
 if v_user is null then raise exception 'Sign in to submit a safety report.'; end if;
 if p_category not in ('unsafe_driving','harassment','identity_mismatch','vehicle_condition','payment_dispute','property_damage','other') then raise exception 'Choose a valid report category.'; end if;
 if p_description is null or char_length(btrim(p_description))<10 or char_length(btrim(p_description))>2000 then raise exception 'Please provide 10 to 2,000 characters describing the issue.'; end if;
 select * into v_booking from public.bookings where id=p_booking_id for share;
 if not found then raise exception 'Booking not found.'; end if;
 if v_booking.customer_id=v_user then v_reported:=v_booking.driver_id;
 elsif v_booking.driver_id=v_user then v_reported:=v_booking.customer_id;
 else raise exception 'Only passengers and assigned drivers on this booking can report an incident.'; end if;
 if v_reported is null then raise exception 'There is no assigned trip participant to report.'; end if;
 insert into public.trip_safety_reports(booking_id,reporter_id,reported_user_id,category,description)
 values(p_booking_id,v_user,v_reported,p_category,btrim(p_description))
 returning id into v_report_id;
 return jsonb_build_object('report_id',v_report_id,'status','open');
end;
$function$;
revoke all on function public.submit_trip_safety_report(uuid,text,text) from public,anon;
grant execute on function public.submit_trip_safety_report(uuid,text,text) to authenticated;

create or replace function public.admin_review_trip_safety_report(p_report_id uuid,p_status text,p_admin_note text default null)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare v_user uuid:=auth.uid(); v_row public.trip_safety_reports%rowtype;
begin
 if v_user is null or not exists(select 1 from public.admin_users a where a.user_id=v_user) then raise exception 'Administrator access required.'; end if;
 if p_status not in ('under_review','resolved','dismissed') then raise exception 'Invalid report status.'; end if;
 if p_admin_note is not null and char_length(p_admin_note)>2000 then raise exception 'Admin note is too long.'; end if;
 update public.trip_safety_reports set status=p_status,admin_note=nullif(btrim(p_admin_note),''),reviewed_at=now(),reviewed_by=v_user
 where id=p_report_id returning * into v_row;
 if not found then raise exception 'Safety report not found.'; end if;
 insert into public.notifications(user_id,notification_type,title,body)
 values(v_row.reporter_id,'safety_report_update','Safety report updated','Your report status is now '||replace(v_row.status,'_',' ')||'.');
 return jsonb_build_object('report_id',v_row.id,'status',v_row.status);
end;
$function$;
revoke all on function public.admin_review_trip_safety_report(uuid,text,text) from public,anon;
grant execute on function public.admin_review_trip_safety_report(uuid,text,text) to authenticated;
alter publication supabase_realtime add table public.trip_safety_reports;

