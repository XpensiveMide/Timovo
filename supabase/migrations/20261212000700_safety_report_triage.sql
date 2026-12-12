-- TIMOVO safety incident triage: priority, ownership and response timestamps.
-- Branch-only. Requires admin MFA for every mutation; does not create a staffed
-- response operation or claim an emergency dispatch service exists.

alter table public.trip_safety_reports
  add column if not exists priority text not null default 'normal'
    check (priority in ('low','normal','high','critical')),
  add column if not exists assigned_admin_id uuid
    references public.admin_users(user_id) on delete set null,
  add column if not exists acknowledged_at timestamptz,
  add column if not exists first_response_at timestamptz,
  add column if not exists closed_at timestamptz;

create index if not exists trip_safety_reports_triage_idx
  on public.trip_safety_reports(priority, created_at)
  where status not in ('resolved','dismissed');

create index if not exists trip_safety_reports_assignee_idx
  on public.trip_safety_reports(assigned_admin_id, created_at desc)
  where assigned_admin_id is not null;

create or replace function public.admin_triage_trip_safety_report(
  p_report_id uuid,
  p_priority text,
  p_assigned_admin_id uuid default null,
  p_status text default null,
  p_admin_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_row public.trip_safety_reports%rowtype;
  v_status text;
  v_priority text;
begin
  perform public.assert_admin_mfa();

  if v_user is null or not exists (
    select 1 from public.admin_users a where a.user_id = v_user
  ) then
    raise exception 'Administrator access required.';
  end if;

  if p_priority not in ('low','normal','high','critical') then
    raise exception 'Invalid safety report priority.';
  end if;
  if p_status is not null and p_status not in ('open','under_review','resolved','dismissed') then
    raise exception 'Invalid safety report status.';
  end if;
  if p_admin_note is not null and char_length(p_admin_note) > 2000 then
    raise exception 'Admin note is too long.';
  end if;
  if p_assigned_admin_id is not null and not exists (
    select 1 from public.admin_users a where a.user_id = p_assigned_admin_id
  ) then
    raise exception 'The assigned account is not an approved administrator.';
  end if;

  v_status := coalesce(p_status, 'under_review');
  v_priority := p_priority;

  update public.trip_safety_reports
  set priority = v_priority,
      assigned_admin_id = p_assigned_admin_id,
      status = v_status,
      admin_note = nullif(btrim(p_admin_note),''),
      acknowledged_at = case
        when p_assigned_admin_id is not null then coalesce(acknowledged_at, now())
        else acknowledged_at
      end,
      first_response_at = case
        when v_status = 'under_review' then coalesce(first_response_at, now())
        else first_response_at
      end,
      closed_at = case
        when v_status in ('resolved','dismissed') then coalesce(closed_at, now())
        else null
      end,
      reviewed_at = now(),
      reviewed_by = v_user
  where id = p_report_id
  returning * into v_row;

  if not found then
    raise exception 'Safety report not found.';
  end if;

  insert into public.notifications(user_id,notification_type,title,body)
  values (
    v_row.reporter_id,
    'safety_report_update',
    'Safety report updated',
    'Your report status is now ' || replace(v_row.status,'_',' ') || '.'
  );

  return pg_catalog.jsonb_build_object(
    'report_id',v_row.id,
    'status',v_row.status,
    'priority',v_row.priority,
    'assigned_admin_id',v_row.assigned_admin_id,
    'acknowledged_at',v_row.acknowledged_at,
    'first_response_at',v_row.first_response_at,
    'closed_at',v_row.closed_at
  );
end;
$function$;

revoke all on function public.admin_triage_trip_safety_report(uuid,text,uuid,text,text) from public, anon;
grant execute on function public.admin_triage_trip_safety_report(uuid,text,uuid,text,text) to authenticated;

comment on column public.trip_safety_reports.priority is
  'Internal triage priority; not an emergency-service response guarantee.';
comment on column public.trip_safety_reports.assigned_admin_id is
  'Allow-listed administrator responsible for reviewing this report.';
comment on column public.trip_safety_reports.acknowledged_at is
  'Timestamp when an administrator was assigned to the report.';
comment on column public.trip_safety_reports.first_response_at is
  'Timestamp when the report first entered under_review.';
comment on column public.trip_safety_reports.closed_at is
  'Timestamp when the report was resolved or dismissed.';
