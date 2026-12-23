alter table public.trip_safety_reports
 add column if not exists triage_acknowledged_at timestamptz,
 add column if not exists triage_acknowledged_by uuid references auth.users(id) on delete set null;
create index if not exists trip_safety_reports_urgent_unacknowledged_idx
 on public.trip_safety_reports(created_at asc)
 where immediate_danger=true and status not in ('resolved','dismissed') and triage_acknowledged_at is null;

create or replace function public.admin_acknowledge_trip_safety_report(p_report_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
 v_user uuid:=auth.uid();
 v_row public.trip_safety_reports%rowtype;
begin
 if not private.timovo_session_is_active() then
  raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501';
 end if;
 perform public.assert_admin_mfa();
 if v_user is null or not exists(select 1 from public.admin_users a where a.user_id=v_user) then
  raise exception 'Administrator access required.' using errcode='42501';
 end if;
 if p_report_id is null then raise exception 'Choose a safety report.'; end if;
 update public.trip_safety_reports
 set triage_acknowledged_at=coalesce(triage_acknowledged_at,now()),
     triage_acknowledged_by=coalesce(triage_acknowledged_by,v_user)
 where id=p_report_id and status not in ('resolved','dismissed')
 returning * into v_row;
 if not found then raise exception 'Open safety report not found.'; end if;
 return jsonb_build_object('report_id',v_row.id,'acknowledged_at',v_row.triage_acknowledged_at,'acknowledged_by',v_row.triage_acknowledged_by);
end;
$function$;
revoke all on function public.admin_acknowledge_trip_safety_report(uuid) from public,anon;
grant execute on function public.admin_acknowledge_trip_safety_report(uuid) to authenticated;
