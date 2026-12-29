-- Refund requests contain passenger financial information and admin decisions.
-- Direct reads require an active TIMOVO session; admin reads additionally require MFA.
drop policy if exists trip_refund_requests_select_own_or_admin on public.trip_refund_requests;
create policy trip_refund_requests_select_own_or_admin on public.trip_refund_requests
for select to authenticated using (
  private.timovo_session_is_active()
  and (
    passenger_id=(select auth.uid())
    or (
      exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
      and coalesce((select auth.jwt())->>'aal','aal1')='aal2'
    )
  )
);

-- Append-only audit trail for refund request creation, decisions, provider claims,
-- and reconciliation changes. The private table has no client-role grants.
create table if not exists private.trip_refund_request_audit_events (
  id uuid primary key default gen_random_uuid(),
  refund_request_id uuid not null references public.trip_refund_requests(id) on delete restrict,
  actor_id uuid,
  event_type text not null check (event_type in (
    'request_created','decision_recorded','submission_claimed','provider_state_changed'
  )),
  old_status text,
  new_status text,
  metadata jsonb not null default '{}'::jsonb check (jsonb_typeof(metadata)='object'),
  created_at timestamptz not null default clock_timestamp()
);
create index if not exists trip_refund_request_audit_request_created_idx
  on private.trip_refund_request_audit_events(refund_request_id,created_at desc);
alter table private.trip_refund_request_audit_events enable row level security;
revoke all on private.trip_refund_request_audit_events from public,anon,authenticated,service_role;

create or replace function private.audit_trip_refund_request_changes()
returns trigger
language plpgsql
security definer
set search_path=''
as $$
declare
  v_event text;
  v_old_status text;
  v_new_status text;
  v_actor uuid:=auth.uid();
begin
  if tg_op='INSERT' then
    v_event:='request_created';
    v_new_status:=new.status;
  else
    v_old_status:=old.status;
    v_new_status:=new.status;
    if old.status is distinct from new.status then
      if new.status in ('approved','rejected') then
        v_event:='decision_recorded';
      elsif old.status='approved' and new.status='processing' then
        v_event:='submission_claimed';
      else
        v_event:='provider_state_changed';
      end if;
    elsif old.provider_refund_id is distinct from new.provider_refund_id
       or old.provider_refund_reference is distinct from new.provider_refund_reference
       or old.provider_status is distinct from new.provider_status
       or old.processed_at is distinct from new.processed_at then
      v_event:='provider_state_changed';
    else
      return new;
    end if;
  end if;

  insert into private.trip_refund_request_audit_events(
    refund_request_id,actor_id,event_type,old_status,new_status,metadata
  ) values (
    new.id,v_actor,v_event,v_old_status,v_new_status,
    jsonb_build_object(
      'amount',new.amount,
      'currency',new.currency,
      'admin_id',new.admin_id,
      'provider_refund_id',new.provider_refund_id,
      'provider_refund_reference',new.provider_refund_reference,
      'provider_status',new.provider_status,
      'processed_at',new.processed_at
    )
  );
  return new;
end;
$$;
revoke all on function private.audit_trip_refund_request_changes() from public,anon,authenticated;
drop trigger if exists trip_refund_request_audit_after_write on public.trip_refund_requests;
create trigger trip_refund_request_audit_after_write
after insert or update on public.trip_refund_requests
for each row execute function private.audit_trip_refund_request_changes();

create or replace function private.prevent_trip_refund_audit_mutation()
returns trigger
language plpgsql
security definer
set search_path=''
as $$
begin
  raise exception 'Refund audit events are append-only';
end;
$$;
revoke all on function private.prevent_trip_refund_audit_mutation() from public,anon,authenticated;
drop trigger if exists trip_refund_audit_no_update on private.trip_refund_request_audit_events;
create trigger trip_refund_audit_no_update
before update or delete on private.trip_refund_request_audit_events
for each row execute function private.prevent_trip_refund_audit_mutation();
