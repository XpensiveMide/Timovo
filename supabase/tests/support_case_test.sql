\set ON_ERROR_STOP on
-- Synthetic identities only.
insert into public.admin_users values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into public.bookings values
 ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','11111111-1111-4111-8111-111111111111','22222222-2222-4222-8222-222222222222','completed'),
 ('cccccccc-cccc-4ccc-8ccc-cccccccccccc','33333333-3333-4333-8333-333333333333','44444444-4444-4444-8444-444444444444','completed');

-- Customer A opens an eligible case, with a valid booking and category.
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000002"}',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000002"}',false);
select set_config('test.active_session','true',false);
set role authenticated;
do $$
declare r jsonb;
begin
 r:=public.customer_open_support_case('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','trip','Synthetic trip issue','Please help with this synthetic support issue.');
 if r->>'status'<>'open' or r->>'case_id' is null then raise exception 'Customer case creation failed: %',r; end if;
 perform set_config('test.support.case_a',r->>'case_id',false);
end $$;
reset role;

-- Customer B opens a separate case; capture identifiers for isolation checks.
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000004"}',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000004"}',false);
set role authenticated;
do $$
declare r jsonb;
begin
 r:=public.customer_open_support_case(null,'partnership','Synthetic partnership','Please contact me about a synthetic fleet partnership.');
 perform set_config('test.support.case_b',r->>'case_id',false);
end $$;
reset role;

-- RLS limits direct reads to the authenticated customer; no direct writes are granted.
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000002"}',false);
set role authenticated;
do $$
declare own_count integer; other_count integer; msg_count integer;
begin
 select count(*) into own_count from public.support_cases;
 select count(*) into other_count from public.support_cases where id=current_setting('test.support.case_b')::uuid;
 select count(*) into msg_count from public.support_case_messages;
 if own_count<>1 or other_count<>0 or msg_count<>1 then
   raise exception 'Customer RLS isolation failed: own %, other %, messages %',own_count,other_count,msg_count;
 end if;
 begin
  insert into public.support_cases(user_id,category,subject)
  values(auth.uid(),'other','Direct write attempt');
  raise exception 'Direct customer table insert unexpectedly succeeded';
 exception when insufficient_privilege then null;
 end;
end $$;
reset role;

-- Customer A cannot reply to Customer B's case or attach B's booking.
set role authenticated;
do $$
begin
 begin
  perform public.customer_send_support_message(current_setting('test.support.case_b')::uuid,'Unauthorized cross-customer reply');
  raise exception 'Cross-customer reply unexpectedly succeeded';
 exception when others then
  if sqlerrm='Cross-customer reply unexpectedly succeeded' then raise; end if;
  if sqlerrm not like 'Support case not found%' then raise; end if;
 end;
 begin
  perform public.customer_open_support_case('cccccccc-cccc-4ccc-8ccc-cccccccccccc','trip','Wrong booking attached','This should not be attached to another account.');
  raise exception 'Foreign booking attachment unexpectedly succeeded';
 exception when others then
  if sqlerrm='Foreign booking attachment unexpectedly succeeded' then raise; end if;
  if sqlerrm not like 'You can only attach a booking%' then raise; end if;
 end;
end $$;
reset role;

-- Message validation and allowed reply behavior.
set role authenticated;
do $$
declare r jsonb;
begin
 begin
  perform public.customer_send_support_message(current_setting('test.support.case_a')::uuid,'   ');
  raise exception 'Blank customer reply unexpectedly succeeded';
 exception when others then
  if sqlerrm='Blank customer reply unexpectedly succeeded' then raise; end if;
  if sqlerrm not like 'Message must be 1–3,000 characters%' then raise; end if;
 end;
 r:=public.customer_send_support_message(current_setting('test.support.case_a')::uuid,'Additional synthetic details.');
 if r->>'status'<>'sent' then raise exception 'Valid customer reply failed: %',r; end if;
end $$;
reset role;

-- AAL1 admin and non-admin AAL2 are both denied.
select set_config('request.jwt.claim.sub','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000001"}',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000002"}',false);
set role authenticated;
do $$
begin
 begin
  perform public.admin_list_support_cases(20);
  raise exception 'AAL1 admin list unexpectedly succeeded';
 exception when insufficient_privilege then null;
 end;
end $$;
reset role;
select set_config('request.jwt.claim.sub','55555555-5555-4555-8555-555555555555',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000006"}',false);
select set_config('request.jwt.claims','{"aal":"aal2","session_id":"f0000000-0000-4000-8000-000000000001"}',false);
set role authenticated;
do $$
begin
 begin
  perform public.admin_list_support_cases(20);
  raise exception 'Non-admin AAL2 list unexpectedly succeeded';
 exception when insufficient_privilege then null;
 end;
end $$;
reset role;

-- Authorized AAL2 admin can list/reply, and notification is generated.
select set_config('request.jwt.claim.sub','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000001"}',false);
select set_config('request.jwt.claims','{"aal":"aal2","session_id":"f0000000-0000-4000-8000-000000000001"}',false);
set role authenticated;
do $$
declare r jsonb; case_id uuid;
begin
 r:=public.admin_list_support_cases(20);
 if jsonb_array_length(r)<>2 then raise exception 'Admin list did not return both synthetic cases: %',r; end if;
 case_id:=current_setting('test.support.case_a')::uuid;
 r:=public.admin_reply_support_case(case_id,'Synthetic support response','waiting_for_user');
 if r->>'status'<>'waiting_for_user' then raise exception 'Admin reply did not update status: %',r; end if;
end $$;
reset role;
-- Verify the notification as the fixture owner; customer RLS intentionally
-- does not grant direct access to the notifications table.
do $$ begin
 if not exists(select 1 from public.notifications where user_id='11111111-1111-4111-8111-111111111111' and notification_type='support_case_update') then
   raise exception 'Customer support notification was not created';
 end if;
end $$;

-- Customer can reply to a waiting case; it reopens as open.
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000002"}',false);
set role authenticated;
do $$
declare r jsonb;
begin
 r:=public.customer_send_support_message(current_setting('test.support.case_a')::uuid,'Customer follow-up after admin response.');
 if r->>'status'<>'sent' then raise exception 'Customer follow-up failed: %',r; end if;
 if (select status from public.support_cases where id=current_setting('test.support.case_a')::uuid)<>'open' then
   raise exception 'Customer reply did not reopen case';
 end if;
end $$;
reset role;

-- Closed/resolved cases reject customer replies; malformed admin input rejected.
select set_config('request.jwt.claim.sub','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000001"}',false);
select set_config('request.jwt.claims','{"aal":"aal2","session_id":"f0000000-0000-4000-8000-000000000001"}',false);
set role authenticated;
do $$
begin
 perform public.admin_reply_support_case(current_setting('test.support.case_a')::uuid,'Closing synthetic case','resolved');
 begin
  perform public.admin_reply_support_case(current_setting('test.support.case_a')::uuid,'bad status','unexpected');
  raise exception 'Invalid admin status unexpectedly succeeded';
 exception when others then
  if sqlerrm='Invalid admin status unexpectedly succeeded' then raise; end if;
  if sqlerrm not like 'Choose a valid case status%' then raise; end if;
 end;
end $$;
reset role;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000002"}',false);
set role authenticated;
do $$
begin
 begin
  perform public.customer_send_support_message(current_setting('test.support.case_a')::uuid,'Reply after resolution');
  raise exception 'Reply to resolved case unexpectedly succeeded';
 exception when others then
  if sqlerrm='Reply to resolved case unexpectedly succeeded' then raise; end if;
  if sqlerrm not like 'This case is closed%' then raise; end if;
 end;
end $$;
reset role;

-- Anonymous execution is denied; session guard also denies authenticated RPC calls.
set role anon;
do $$
begin
 begin
  perform public.customer_list_support_cases();
  raise exception 'Anonymous list unexpectedly succeeded';
 exception when insufficient_privilege then null;
 end;
end $$;
reset role;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000002"}',false);
delete from auth.sessions where id='f0000000-0000-4000-8000-000000000002';
set role authenticated;
do $$
begin
 begin
  perform public.customer_list_support_cases();
  raise exception 'Inactive session list unexpectedly succeeded';
 exception when insufficient_privilege then null;
 end;
end $$;
reset role;
select 'PASS: synthetic support-case ownership, booking attachment, message lifecycle, RLS, notifications, MFA, role and session gates' as test_result;
