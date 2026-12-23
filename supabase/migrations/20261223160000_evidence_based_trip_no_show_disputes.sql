-- Evidence-based no-show reports. This records disputes only; it never auto-cancels or penalises either participant.
create table if not exists public.trip_no_show_reports (
 id uuid primary key default gen_random_uuid(),
 booking_id uuid not null references public.bookings(id) on delete cascade,
 reporter_id uuid not null references auth.users(id) on delete cascade,
 reported_user_id uuid not null references auth.users(id) on delete cascade,
 reporter_role text not null check (reporter_role in ('passenger','driver')),
 statement text not null check (char_length(btrim(statement)) between 10 and 1200),
 evidence jsonb not null default '{}'::jsonb check (jsonb_typeof(evidence)='object'),
 status text not null default 'open' check (status in ('open','reviewed')),
 outcome text check (outcome in ('confirmed','not_confirmed','inconclusive')),
 admin_note text,
 created_at timestamptz not null default now(),
 reviewed_at timestamptz,
 reviewed_by uuid references auth.users(id) on delete set null,
 unique(booking_id,reporter_id),
 check ((status='open' and outcome is null and reviewed_at is null) or (status='reviewed' and outcome is not null and reviewed_at is not null))
);
create index if not exists trip_no_show_reports_open_created_idx on public.trip_no_show_reports(created_at asc) where status='open';
create index if not exists trip_no_show_reports_reporter_idx on public.trip_no_show_reports(reporter_id,created_at desc);
alter table public.trip_no_show_reports enable row level security;
revoke all on public.trip_no_show_reports from public,anon,authenticated;

create or replace function public.submit_trip_no_show_report(p_booking_id uuid,p_statement text)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare
 v_user uuid:=auth.uid(); v_booking public.bookings%rowtype; v_reported uuid; v_role text;
 v_threshold timestamptz; v_location record; v_distance_m double precision; v_evidence jsonb:='{}'::jsonb; v_report_id uuid;
begin
 if v_user is null or not private.timovo_session_is_active() then raise exception 'Sign in with your active TIMOVO session.' using errcode='42501'; end if;
 if exists(select 1 from public.admin_users where user_id=v_user) then raise exception 'Admin accounts cannot submit trip no-show reports.' using errcode='42501'; end if;
 if p_statement is null or char_length(btrim(p_statement))<10 or char_length(btrim(p_statement))>1200 then raise exception 'Explain what happened in 10 to 1,200 characters.'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_booking_id::text,0));
 select * into v_booking from public.bookings where id=p_booking_id for update;
 if not found then raise exception 'Trip not found.'; end if;
 if v_booking.customer_id=v_user then
  v_role:='passenger'; v_reported:=v_booking.driver_id;
  if v_reported is null or v_booking.status<>'accepted' or v_booking.driver_arrived_at is not null then raise exception 'A driver no-show report is available only while your assigned driver has not arrived.'; end if;
  v_threshold:=coalesce(v_booking.scheduled_at,v_booking.created_at)+interval '15 minutes';
  if now()<v_threshold then raise exception 'Please allow the 15-minute arrival window before reporting a driver no-show.'; end if;
  v_evidence:=jsonb_build_object('booking_status',v_booking.status,'created_at',v_booking.created_at,'scheduled_at',v_booking.scheduled_at,'eligible_after',v_threshold,'driver_arrived_at',v_booking.driver_arrived_at,'rule','assigned driver had not arrived 15 minutes after scheduled or requested time');
 elsif v_booking.driver_id=v_user then
  v_role:='driver'; v_reported:=v_booking.customer_id;
  if v_booking.status<>'arrived' or v_booking.driver_arrived_at is null then raise exception 'A passenger no-show report requires the trip to be marked arrived.'; end if;
  if now()<v_booking.driver_arrived_at+interval '5 minutes' then raise exception 'Wait at least five minutes after marking arrival before reporting a passenger no-show.'; end if;
  if v_booking.pickup_latitude is null or v_booking.pickup_longitude is null then raise exception 'Pickup coordinates are unavailable; no-show evidence cannot be verified.'; end if;
  select l.latitude,l.longitude,l.accuracy_m,l.updated_at into v_location
  from public.driver_locations l where l.booking_id=v_booking.id and l.driver_id=v_user
   and l.latitude between -90 and 90 and l.longitude between -180 and 180
   and l.updated_at between now()-interval '120 seconds' and now()+interval '30 seconds'
  order by l.updated_at desc limit 1;
  if not found then raise exception 'A recent driver location update is required to verify arrival at pickup.'; end if;
  v_distance_m:=6371000*2*asin(sqrt(
   power(sin(radians(v_location.latitude-v_booking.pickup_latitude)/2),2)+
   cos(radians(v_booking.pickup_latitude))*cos(radians(v_location.latitude))*
   power(sin(radians(v_location.longitude-v_booking.pickup_longitude)/2),2)));
  if v_distance_m>250 or coalesce(v_location.accuracy_m,9999)>100 then raise exception 'The latest location does not reliably confirm arrival within 250 metres of pickup.'; end if;
  v_evidence:=jsonb_build_object('booking_status',v_booking.status,'driver_arrived_at',v_booking.driver_arrived_at,'eligible_after',v_booking.driver_arrived_at+interval '5 minutes','location_updated_at',v_location.updated_at,'location_accuracy_m',v_location.accuracy_m,'distance_to_pickup_m',round(v_distance_m::numeric,1),'rule','driver waited five minutes with recent location within 250 metres of pickup');
 else
  raise exception 'Only the passenger or assigned driver for this trip can submit a no-show report.' using errcode='42501';
 end if;
 if v_reported is null then raise exception 'No assigned participant can be reported.'; end if;
 insert into public.trip_no_show_reports(booking_id,reporter_id,reported_user_id,reporter_role,statement,evidence)
 values(p_booking_id,v_user,v_reported,v_role,btrim(p_statement),v_evidence) returning id into v_report_id;
 insert into public.notifications(user_id,notification_type,title,body,booking_id)
 values(v_user,'trip_no_show_report_received','No-show report received','Your report has been recorded for review. No fee or penalty is applied automatically.',p_booking_id);
 insert into public.notifications(user_id,notification_type,title,body,booking_id)
 select a.user_id,'trip_no_show_review_required','Trip no-show dispute needs review','A participant submitted an evidence-based no-show report. Reference: '||v_report_id::text,p_booking_id from public.admin_users a;
 return jsonb_build_object('report_id',v_report_id,'status','open','automatic_penalty',false,'automatic_cancellation',false);
end $$;

create or replace function public.get_my_trip_no_show_reports()
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_result jsonb;
begin
 if v_user is null or not private.timovo_session_is_active() then raise exception 'Sign in with your active TIMOVO session to view your reports.' using errcode='42501'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',r.id,'booking_id',r.booking_id,'reporter_role',r.reporter_role,'statement',r.statement,'status',r.status,'outcome',r.outcome,'admin_note',r.admin_note,'created_at',r.created_at,'reviewed_at',r.reviewed_at) order by r.created_at desc),'[]'::jsonb)
 into v_result from public.trip_no_show_reports r where r.reporter_id=v_user or r.reported_user_id=v_user;
 return v_result;
end $$;

create or replace function public.admin_list_trip_no_show_reports()
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_result jsonb;
begin
 if not private.timovo_session_is_active() then raise exception 'Active administrator session required.' using errcode='42501'; end if;
 perform public.assert_admin_mfa();
 if not exists(select 1 from public.admin_users where user_id=auth.uid()) then raise exception 'Administrator access required.' using errcode='42501'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',r.id,'booking_id',r.booking_id,'reporter_id',r.reporter_id,'reported_user_id',r.reported_user_id,'reporter_role',r.reporter_role,'statement',r.statement,'evidence',r.evidence,'status',r.status,'outcome',r.outcome,'admin_note',r.admin_note,'created_at',r.created_at) order by r.created_at asc),'[]'::jsonb)
 into v_result from (select * from public.trip_no_show_reports order by created_at asc limit 200) r;
 return v_result;
end $$;

create or replace function public.admin_resolve_trip_no_show_report(p_report_id uuid,p_outcome text,p_admin_note text)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_report public.trip_no_show_reports%rowtype;
begin
 if not private.timovo_session_is_active() then raise exception 'Active administrator session required.' using errcode='42501'; end if;
 perform public.assert_admin_mfa();
 if not exists(select 1 from public.admin_users where user_id=auth.uid()) then raise exception 'Administrator access required.' using errcode='42501'; end if;
 if p_outcome not in ('confirmed','not_confirmed','inconclusive') then raise exception 'Choose a valid review outcome.'; end if;
 if char_length(coalesce(p_admin_note,''))<10 or char_length(coalesce(p_admin_note,''))>2000 then raise exception 'An admin note between 10 and 2,000 characters is required.'; end if;
 update public.trip_no_show_reports set status='reviewed',outcome=p_outcome,admin_note=btrim(p_admin_note),reviewed_at=now(),reviewed_by=auth.uid()
 where id=p_report_id and status='open' returning * into v_report;
 if not found then raise exception 'Open no-show report not found.'; end if;
 insert into public.notifications(user_id,notification_type,title,body,booking_id)
 values(v_report.reporter_id,'trip_no_show_report_reviewed','No-show report reviewed','Your no-show report has been reviewed. Outcome: '||p_outcome||'.',v_report.booking_id),
       (v_report.reported_user_id,'trip_no_show_report_reviewed','Trip no-show report reviewed','A no-show report involving your trip has been reviewed. Outcome: '||p_outcome||'.',v_report.booking_id);
 return jsonb_build_object('report_id',v_report.id,'status','reviewed','outcome',p_outcome,'automatic_penalty',false);
end $$;

revoke all on function public.submit_trip_no_show_report(uuid,text) from public,anon;
revoke all on function public.get_my_trip_no_show_reports() from public,anon;
revoke all on function public.admin_list_trip_no_show_reports() from public,anon;
revoke all on function public.admin_resolve_trip_no_show_report(uuid,text,text) from public,anon;
grant execute on function public.submit_trip_no_show_report(uuid,text) to authenticated;
grant execute on function public.get_my_trip_no_show_reports() to authenticated;
grant execute on function public.admin_list_trip_no_show_reports() to authenticated;
grant execute on function public.admin_resolve_trip_no_show_report(uuid,text,text) to authenticated;
