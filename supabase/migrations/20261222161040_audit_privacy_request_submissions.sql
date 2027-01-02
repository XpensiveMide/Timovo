
alter table public.timovo_privacy_request_events
  drop constraint timovo_privacy_request_events_event_type_check;
alter table public.timovo_privacy_request_events
  add constraint timovo_privacy_request_events_event_type_check
  check (event_type = any (array['request_submitted','status_changed','admin_note_changed']::text[]));

create or replace function private.audit_privacy_request_admin_decision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_event_type text;
  v_old_status text;
begin
  if tg_op = 'INSERT' then
    v_event_type := 'request_submitted';
    v_old_status := null;
  else
    v_old_status := old.status;
    if new.status is distinct from old.status then
      v_event_type := 'status_changed';
    elsif new.admin_note is distinct from old.admin_note then
      v_event_type := 'admin_note_changed';
    else
      return new;
    end if;
  end if;

  insert into public.timovo_privacy_request_events
    (request_id, actor_user_id, old_status, new_status, event_type, occurred_at)
  values
    (new.id, (select auth.uid()), v_old_status, new.status, v_event_type, now());

  return new;
end;
$function$;

drop trigger if exists trg_audit_privacy_request_admin_decision
  on public.timovo_privacy_requests;

create trigger trg_audit_privacy_request_admin_decision
after insert or update of status, admin_note
on public.timovo_privacy_requests
for each row
execute function private.audit_privacy_request_admin_decision();
