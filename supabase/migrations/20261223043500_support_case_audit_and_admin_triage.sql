alter table public.support_cases drop constraint if exists support_cases_priority_check;
alter table public.support_cases add constraint support_cases_priority_check check (priority in ('normal','high','urgent'));

create table if not exists public.support_case_internal_notes (
 id uuid primary key default gen_random_uuid(),
 case_id uuid not null references public.support_cases(id) on delete restrict,
 author_id uuid not null references auth.users(id) on delete restrict,
 body text not null check (char_length(btrim(body)) between 1 and 2000),
 created_at timestamptz not null default now()
);
create index if not exists support_case_internal_notes_case_created_idx
 on public.support_case_internal_notes(case_id,created_at);
alter table public.support_case_internal_notes enable row level security;
revoke all on public.support_case_internal_notes from public,anon,authenticated;

create table if not exists public.support_case_audit_events (
 id uuid primary key default gen_random_uuid(),
 case_id uuid not null references public.support_cases(id) on delete restrict,
 actor_id uuid references auth.users(id) on delete set null,
 event_type text not null check (event_type in ('case_opened','case_changed','message_sent','priority_changed','internal_note_added')),
 metadata jsonb not null default '{}'::jsonb check (jsonb_typeof(metadata)='object'),
 created_at timestamptz not null default now()
);
create index if not exists support_case_audit_case_created_idx
 on public.support_case_audit_events(case_id,created_at desc);
alter table public.support_case_audit_events enable row level security;
revoke all on public.support_case_audit_events from public,anon,authenticated;

create or replace function private.audit_support_case_activity()
returns trigger language plpgsql security definer set search_path=''
as $$
declare v_actor uuid:=auth.uid();
begin
 if tg_table_name='support_cases' then
  if tg_op='INSERT' then
   insert into public.support_case_audit_events(case_id,actor_id,event_type,metadata)
   values(new.id,coalesce(v_actor,new.user_id),'case_opened',
    jsonb_build_object('category',new.category,'priority',new.priority,'status',new.status));
   return new;
  end if;
  if old.status is distinct from new.status or old.priority is distinct from new.priority then
   insert into public.support_case_audit_events(case_id,actor_id,event_type,metadata)
   values(new.id,v_actor,case when old.priority is distinct from new.priority then 'priority_changed' else 'case_changed' end,
    jsonb_build_object('old_status',old.status,'new_status',new.status,
      'old_priority',old.priority,'new_priority',new.priority));
  end if;
  return new;
 elsif tg_table_name='support_case_messages' then
  insert into public.support_case_audit_events(case_id,actor_id,event_type,metadata)
  values(new.case_id,new.sender_id,'message_sent',
    jsonb_build_object('sender_is_admin',new.sender_is_admin));
  return new;
 end if;
 return null;
end;
$$;
revoke all on function private.audit_support_case_activity() from public,anon,authenticated;
drop trigger if exists support_case_audit_after_write on public.support_cases;
create trigger support_case_audit_after_write
 after insert or update of status,priority on public.support_cases
 for each row execute function private.audit_support_case_activity();
drop trigger if exists support_case_message_audit_after_insert on public.support_case_messages;
create trigger support_case_message_audit_after_insert
 after insert on public.support_case_messages
 for each row execute function private.audit_support_case_activity();

create or replace function public.admin_triage_support_case(
 p_case_id uuid,p_priority text,p_internal_note text
) returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_case public.support_cases%rowtype; v_note uuid;
begin
 if not private.timovo_session_is_active() then
  raise exception 'TIMOVO session is no longer active' using errcode='42501';
 end if;
 perform public.assert_admin_mfa();
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) then
  raise exception 'Administrator access required' using errcode='42501';
 end if;
 if p_priority not in ('normal','high','urgent') then raise exception 'Choose a valid priority'; end if;
 if char_length(btrim(coalesce(p_internal_note,''))) not between 5 and 2000 then
  raise exception 'Internal triage note must be 5–2,000 characters';
 end if;
 select * into v_case from public.support_cases where id=p_case_id
  and status not in ('resolved','closed') for update;
 if not found then raise exception 'Open support case not found'; end if;
 update public.support_cases set priority=p_priority,updated_at=now() where id=p_case_id;
 insert into public.support_case_internal_notes(case_id,author_id,body)
 values(p_case_id,auth.uid(),btrim(p_internal_note)) returning id into v_note;
 insert into public.support_case_audit_events(case_id,actor_id,event_type,metadata)
 values(p_case_id,auth.uid(),'internal_note_added',jsonb_build_object('note_id',v_note,'priority',p_priority));
 return jsonb_build_object('case_id',p_case_id,'priority',p_priority,'note_id',v_note);
end;
$$;
revoke all on function public.admin_triage_support_case(uuid,text,text) from public,anon;
grant execute on function public.admin_triage_support_case(uuid,text,text) to authenticated;

create or replace function public.admin_list_support_cases(p_limit integer default 100)
returns jsonb language plpgsql stable security definer set search_path=''
as $$
declare v_user uuid:=auth.uid();
begin
 if not private.timovo_session_is_active() then
  raise exception 'TIMOVO session is no longer active' using errcode='42501';
 end if;
 perform public.assert_admin_mfa();
 if v_user is null or not exists(select 1 from public.admin_users a where a.user_id=v_user) then
  raise exception 'Administrator access required' using errcode='42501';
 end if;
 return coalesce((select jsonb_agg(jsonb_build_object(
  'id',c.id,'case_number',c.case_number,'user_id',c.user_id,'booking_id',c.booking_id,
  'category',c.category,'subject',c.subject,'status',c.status,'priority',c.priority,
  'created_at',c.created_at,'updated_at',c.updated_at,
  'messages',coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'sender_id',m.sender_id,
   'sender_is_admin',m.sender_is_admin,'body',m.body,'created_at',m.created_at) order by m.created_at)
   from public.support_case_messages m where m.case_id=c.id),'[]'::jsonb),
  'internal_notes',coalesce((select jsonb_agg(jsonb_build_object('id',n.id,'body',n.body,'created_at',n.created_at)
   order by n.created_at) from public.support_case_internal_notes n where n.case_id=c.id),'[]'::jsonb)
 ) order by case when c.priority='urgent' then 0 when c.priority='high' then 1 else 2 end,c.updated_at asc)
 from public.support_cases c where c.status not in ('resolved','closed')
 limit greatest(1,least(coalesce(p_limit,100),200))),'[]'::jsonb);
end;
$$;
revoke all on function public.admin_list_support_cases(integer) from public,anon;
grant execute on function public.admin_list_support_cases(integer) to authenticated;
