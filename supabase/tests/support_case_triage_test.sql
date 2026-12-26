do $$
declare v_count integer; v_def text; v_author_nullable text;
begin
 if to_regclass('public.support_case_internal_notes') is null
  or to_regclass('public.support_case_audit_events') is null then
  raise exception 'Support audit/notes tables are missing';
 end if;
 select count(*) into v_count from pg_trigger
  where tgname in ('support_case_audit_after_write','support_case_message_audit_after_insert')
   and not tgisinternal;
 if v_count<>2 then raise exception 'Support audit triggers are missing'; end if;
 if not (select relrowsecurity from pg_class where oid='public.support_case_internal_notes'::regclass)
  or not (select relrowsecurity from pg_class where oid='public.support_case_audit_events'::regclass) then
  raise exception 'Private support tables must have RLS enabled';
 end if;
 if has_table_privilege('anon','public.support_case_internal_notes','SELECT')
  or has_table_privilege('authenticated','public.support_case_internal_notes','SELECT')
  or has_table_privilege('anon','public.support_case_audit_events','SELECT')
  or has_table_privilege('authenticated','public.support_case_audit_events','SELECT') then
  raise exception 'Private support tables must not be directly readable';
 end if;
 if has_function_privilege('anon','public.admin_triage_support_case(uuid,text,text)','EXECUTE')
  or not has_function_privilege('authenticated','public.admin_triage_support_case(uuid,text,text)','EXECUTE') then
  raise exception 'Support triage RPC grants are incorrect';
 end if;
 select is_nullable into v_author_nullable from information_schema.columns
  where table_schema='public' and table_name='support_case_internal_notes' and column_name='author_id';
 if v_author_nullable<>'YES' then raise exception 'Internal notes must survive author deletion'; end if;
 select pg_get_constraintdef(oid) into v_def from pg_constraint where conrelid='public.support_cases'::regclass and conname='support_cases_priority_check';
 if position('high' in v_def)=0 then raise exception 'High priority tier is missing'; end if;
 select pg_get_functiondef('public.admin_list_support_cases(integer)'::regprocedure) into v_def;
 if position('audit_events' in v_def)=0 or position('internal_notes' in v_def)=0 then
  raise exception 'Admin support queue must expose private notes and audit timeline';
 end if;
 if position('from (' in lower(v_def))=0
  or position('select * from public.support_cases' in lower(v_def))=0
  or position('limit greatest' in lower(v_def))=0
  or position('updated_at asc' in lower(v_def))=0
  or position('id asc' in lower(v_def))=0
  or position('from (' in lower(v_def))>position('limit greatest' in lower(v_def)) then
  raise exception 'Support queue must limit ordered rows before aggregation';
 end if;
 if position('c.updated_at asc' in lower(v_def))=0
  or position('c.id asc' in lower(v_def))=0 then
  raise exception 'Support queue must preserve stable ordering inside aggregation';
 end if;
 select pg_get_functiondef('public.admin_triage_support_case(uuid,text,text)'::regprocedure) into v_def;
 if position('assert_admin_mfa' in v_def)=0 or position('internal_note_added' in v_def)=0 then
  raise exception 'Support triage must require MFA and record private notes';
 end if;
 raise notice 'Support triage security and audit regression checks passed';
end $$;
