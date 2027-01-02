\set ON_ERROR_STOP on
do $roles$ begin create role service_role nologin; exception when duplicate_object then null; end $roles$;
do $roles$ begin create role authenticated nologin; exception when duplicate_object then null; end $roles$;
do $roles$ begin create role anon nologin; exception when duplicate_object then null; end $roles$;
create schema if not exists auth;
create schema if not exists private;
create or replace function auth.role() returns text language sql stable
as $authrole$ select current_setting('request.jwt.claim.role',true) $authrole$;
\ir ../migrations/20270102000200_paystack_webhook_receipt_inbox.sql
set role service_role;
select set_config('request.jwt.claim.role','service_role',false);
do $test$
declare s text; t uuid; t2 uuid; n integer;
begin
 select claim_status,claim_token into s,t from public.claim_paystack_webhook_event(
 'paystack:test:charge.success:TIMOVO-REF-1','charge.success','TIMOVO-REF-1',repeat('a',64),120);
 if s<>'claimed' or t is null then raise exception 'initial claim failed'; end if;
 select claim_status,claim_token into s,t2 from public.claim_paystack_webhook_event(
 'paystack:test:charge.success:TIMOVO-REF-1','charge.success','TIMOVO-REF-1',repeat('a',64),120);
 if s<>'busy' or t2 is not null then raise exception 'concurrent duplicate not blocked'; end if;
 if public.complete_paystack_webhook_event('paystack:test:charge.success:TIMOVO-REF-1',repeat('a',64),gen_random_uuid()) then
  raise exception 'wrong lease token completed receipt'; end if;
 if not public.complete_paystack_webhook_event('paystack:test:charge.success:TIMOVO-REF-1',repeat('a',64),t) then
  raise exception 'valid lease token failed to complete'; end if;
 select claim_status into s from public.claim_paystack_webhook_event(
 'paystack:test:charge.success:TIMOVO-REF-1','charge.success','TIMOVO-REF-1',repeat('a',64),120);
 if s<>'completed' then raise exception 'completed duplicate was reclaimed'; end if;
 begin
  perform * from public.claim_paystack_webhook_event(
  'paystack:test:charge.success:TIMOVO-REF-1','charge.success','TIMOVO-REF-1',repeat('b',64),120);
  raise exception 'conflicting payload digest accepted';
 exception when others then if sqlerrm='conflicting payload digest accepted' then raise; end if; end;
 select claim_status,claim_token into s,t from public.claim_paystack_webhook_event(
 'paystack:test:transfer.success:tmv_transfer_1','transfer.success','tmv_transfer_1',repeat('c',64),120);
 if s<>'claimed' then raise exception 'retry fixture claim failed'; end if;
 if not public.fail_paystack_webhook_event('paystack:test:transfer.success:tmv_transfer_1',repeat('c',64),t,'temporary provider error') then
  raise exception 'failed receipt not recorded'; end if;
 select claim_status,claim_token into s,t2 from public.claim_paystack_webhook_event(
 'paystack:test:transfer.success:tmv_transfer_1','transfer.success','tmv_transfer_1',repeat('c',64),120);
 if s<>'claimed' or t2 is null or t2=t then raise exception 'failed receipt not reclaimed'; end if;
 update private.paystack_webhook_events set lease_until=clock_timestamp()-interval '1 second'
 where idempotency_key='paystack:test:transfer.success:tmv_transfer_1';
 select claim_status,claim_token into s,t from public.claim_paystack_webhook_event(
 'paystack:test:transfer.success:tmv_transfer_1','transfer.success','tmv_transfer_1',repeat('c',64),120);
 if s<>'claimed' or t is null then raise exception 'expired lease not reclaimed'; end if;
 if public.complete_paystack_webhook_event('paystack:test:transfer.success:tmv_transfer_1',repeat('c',64),t2) then
  raise exception 'stale lease owner completed after takeover'; end if;
 if has_function_privilege('anon','public.claim_paystack_webhook_event(text,text,text,text,integer)','EXECUTE')
  or has_function_privilege('authenticated','public.claim_paystack_webhook_event(text,text,text,text,integer)','EXECUTE')
  or has_function_privilege('anon','public.complete_paystack_webhook_event(text,text,uuid)','EXECUTE')
  or has_function_privilege('authenticated','public.complete_paystack_webhook_event(text,text,uuid)','EXECUTE')
  or has_function_privilege('anon','public.fail_paystack_webhook_event(text,text,uuid,text)','EXECUTE')
  or has_function_privilege('authenticated','public.fail_paystack_webhook_event(text,text,uuid,text)','EXECUTE') then
  raise exception 'API roles have webhook inbox execution rights'; end if;
 if not has_function_privilege('service_role','public.claim_paystack_webhook_event(text,text,text,text,integer)','EXECUTE')
  or not has_function_privilege('service_role','public.complete_paystack_webhook_event(text,text,uuid)','EXECUTE')
  or not has_function_privilege('service_role','public.fail_paystack_webhook_event(text,text,uuid,text)','EXECUTE') then
  raise exception 'service role cannot execute all receipt RPCs'; end if;
 if exists(
  select 1 from pg_class c join pg_namespace ns on ns.oid=c.relnamespace
  where ns.nspname='private' and c.relname='paystack_webhook_events'
   and (has_table_privilege('anon',c.oid,'SELECT')
    or has_table_privilege('authenticated',c.oid,'SELECT')
    or has_table_privilege('service_role',c.oid,'SELECT'))
 ) then raise exception 'Direct receipt table reads must remain revoked'; end if;
 if not exists(
  select 1 from pg_class c join pg_namespace ns on ns.oid=c.relnamespace
  where ns.nspname='private' and c.relname='paystack_webhook_events' and c.relrowsecurity
 ) then raise exception 'Receipt table RLS must remain enabled'; end if;
end;$test$;
reset role;
do $verify_receipts$
declare n integer;
begin
 select count(*) into n from private.paystack_webhook_events;
 if n<>2 then raise exception 'expected two receipts, got %',n; end if;
end;$verify_receipts$;
select 'PASS: receipt idempotency, lease concurrency, retries, takeover, payload conflict and grants' as test_result;
