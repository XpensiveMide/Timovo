\set ON_ERROR_STOP on
insert into public.admin_users(user_id) values('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into public.trip_payment_attempts(id,provider,provider_reference,status,amount,amount_refunded)
values('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','paystack','TIMOVO-PAYMENT-1','succeeded',1000,0);
insert into public.trip_refund_requests(id,payment_attempt_id,amount,passenger_reason,status)
values('cccccccc-cccc-4ccc-8ccc-cccccccccccc','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',250,'Test refund reason','approved');
select set_config('request.jwt.claim.sub','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',false);
select set_config('request.jwt.claims','{"aal":"aal2"}',false);
select set_config('test.active_session','true',false);
set role authenticated;
do $proc$
declare r jsonb;
begin
 r:=public.admin_claim_trip_refund_submission('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
 if r->>'action'<>'submit' then raise exception 'First approved claim must submit: %',r; end if;
 if r->>'refund_reference'<>'TIMOVO_REFUND_cccccccccccc4ccc8ccccccccccccccc' then raise exception 'Stable refund reference was not returned: %',r; end if;
 r:=public.admin_claim_trip_refund_submission('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
 if r->>'action'<>'reconcile' then raise exception 'Repeat claim must be reconciliation-only: %',r; end if;
end $proc$;
reset role;
update public.trip_payment_attempts set status='refunded',amount_refunded=1000
where id='bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
update public.trip_refund_requests set status='needs_attention'
where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
set role authenticated;
do $proc$
declare r jsonb;
begin
 r:=public.admin_claim_trip_refund_submission('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
 if r->>'action'<>'reconcile' then raise exception 'Needs-attention request must reconcile even after payment fully refunded: %',r; end if;
end $proc$;
reset role;
update public.trip_refund_requests set status='processed'
where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';
set role authenticated;
do $proc$
declare r jsonb;
begin
 r:=public.admin_claim_trip_refund_submission('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
 if r->>'action'<>'reconcile' or r->>'request_status'<>'processed' then
   raise exception 'Processed refund must be claimable only for reconciliation: %',r;
 end if;
end $proc$;
reset role;
do $proc$
begin
 if (select status from public.trip_refund_requests where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc')<>'processed' then
   raise exception 'Processed refund status must remain terminal during reconciliation claim';
 end if;
end $proc$;
select set_config('request.jwt.claims','{"aal":"aal1"}',false);
set role authenticated;
do $proc$
begin
 begin
  perform public.admin_claim_trip_refund_submission('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
  raise exception 'MFA1 administrator must be rejected';
 exception when insufficient_privilege then null;
 end;
end $proc$;
reset role;
select set_config('request.jwt.claims','{"aal":"aal2"}',false);
select set_config('test.active_session','false',false);
set role authenticated;
do $proc$
begin
 begin
  perform public.admin_claim_trip_refund_submission('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
  raise exception 'Inactive session must be rejected';
 exception when insufficient_privilege then null;
 end;
end $proc$;
reset role;
select 'PASS: one-time submit claim, repeat reconciliation-only claim, needs-attention recovery, processed reconciliation-only recovery, MFA and live-session gates' as test_result;
