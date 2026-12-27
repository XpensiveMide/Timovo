-- Forward-compatible correction for installations that already applied the
-- original support-case timeline migration before its bounded ordering fix.
-- Keep this as a new migration; never rely on editing an applied migration.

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
   order by n.created_at) from public.support_case_internal_notes n where n.case_id=c.id),'[]'::jsonb),
  'audit_events',coalesce((select jsonb_agg(jsonb_build_object('id',e.id,'event_type',e.event_type,
   'metadata',e.metadata,'created_at',e.created_at) order by e.created_at desc)
   from (select * from public.support_case_audit_events where case_id=c.id order by created_at desc limit 50) e),'[]'::jsonb)
 ) order by case when c.priority='urgent' then 0 when c.priority='high' then 1 else 2 end,c.updated_at asc,c.id asc)
 from (
  select * from public.support_cases
  where status not in ('resolved','closed')
  order by case when priority='urgent' then 0 when priority='high' then 1 else 2 end, updated_at asc, id asc
  limit greatest(1,least(coalesce(p_limit,100),200))
 ) c),'[]'::jsonb);
end;
$$;
revoke all on function public.admin_list_support_cases(integer) from public,anon;
grant execute on function public.admin_list_support_cases(integer) to authenticated;
