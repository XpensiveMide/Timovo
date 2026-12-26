\set ON_ERROR_STOP on

-- Synthetic-only claim test for admin_claim_trip_refund_submission.
create schema if not exists auth;
create schema if not exists private;

create or replace function auth.uid() returns uuid
language sql stable
as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;

create or replace function auth.jwt() returns jsonb
language sql stable
as $$ select coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,'{}'::jsonb) $$;

create or replace function private.timovo_session_is_active() returns boolean
language sql stable
as $$ select current_setting('request.jwt.claim.session_active',true)='true' $$;

create table if not exists public.admin_users(user_id uuid primary key);
-- The preceding webhook fixture creates a minimal refund table; extend it
-- for the claim RPC contract without replacing its existing schema.
alter table public.trip_refund_requests
  add column if not exists amount numeric(12,2),
  add column if not exists passenger_reason text;
truncate table public.trip_refund_requests;

insert into public.admin_users(user_id)
values ('00000000-0000-0000-0000-000000000099');

insert into public.trip_payment_attempts(
  id,booking_id,payer_id,provider,provider_reference,idempotency_key,amount,currency,status
) values
 ('00000000-0000-0000-0000-000000000091','00000000-0000-0000-0000-000000000081','00000000-0000-0000-0000-000000000099','paystack','TIMOVO_TEST_CHARGE_91','test-refund-91',1000,'NGN','succeeded'),
 ('00000000-0000-0000-0000-000000000092','00000000-0000-0000-0000-000000000082','00000000-0000-0000-0000-000000000099','paystack','TIMOVO_TEST_CHARGE_92','test-refund-92',1000,'NGN','succeeded'),
 ('00000000-0000-0000-0000-000000000093','00000000-0000-0000-0000-000000000083','00000000-0000-0000-0000-000000000099','paystack','TIMOVO_TEST_CHARGE_93','test-refund-93',1000,'NGN','succeeded');

insert into public.trip_refund_requests(id,payment_attempt_id,amount,passenger_reason,status,provider_refund_id,provider_refund_reference)
values
 ('00000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000091',250,'synthetic existing provider ID','approved','paystack-refund-existing-1',null),
 ('00000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000092',250,'synthetic first submission','approved',null,null),
 ('00000000-0000-0000-0000-000000000004','00000000-0000-0000-0000-000000000093',250,'synthetic existing provider reference','approved',null,'PAYSTACK_EXISTING_REF_4');

-- Simulate a locally reconciled full payment while its refund request still
-- awaits review; the existing provider refund identity must remain lookup-only.
update public.trip_payment_attempts
set status='refunded',amount_refunded=250
where id='00000000-0000-0000-0000-000000000091';

\i supabase/migrations/20261226100000_reconcile_existing_paystack_refund_identity.sql

set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000099',false);
select set_config('request.jwt.claims','{"aal":"aal2","sub":"00000000-0000-0000-0000-000000000099"}',false);
select set_config('request.jwt.claim.session_active','true',false);

do $claims$
declare
  v_existing jsonb;
  v_first jsonb;
  v_repeat jsonb;
begin
  v_existing := public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000001');
  if v_existing->>'action' <> 'reconcile' or v_existing->>'request_status' <> 'processing' then
    raise exception 'Existing provider refund ID must return lookup-only processing claim: %',v_existing;
  end if;
  if v_existing->>'refund_reference' <> 'TIMOVO_REFUND_00000000000000000000000000000001' then
    raise exception 'Stable refund reference missing from reconciliation claim: %',v_existing;
  end if;

  -- A pre-existing provider reference without an ID is also reconciliation-only.
  v_repeat := public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000004');
  if v_repeat->>'action' <> 'reconcile'
    or v_repeat->>'refund_reference' <> 'PAYSTACK_EXISTING_REF_4'
    or v_repeat->>'request_status' <> 'processing' then
    raise exception 'Existing provider refund reference must be preserved and reconciled only: %',v_repeat;
  end if;

  v_first := public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000002');
  if v_first->>'action' <> 'submit' or v_first->>'request_status' <> 'processing' then
    raise exception 'A first approved refund must be atomically claimed for submission: %',v_first;
  end if;

  -- A second call after the first claim must be lookup-only, never a second POST.
  v_repeat := public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000002');
  if v_repeat->>'action' <> 'reconcile' or v_repeat->>'request_status' <> 'processing' then
    raise exception 'A repeated claim must be lookup-only after the first submission claim: %',v_repeat;
  end if;
  if (v_repeat->>'refund_reference') <> (v_first->>'refund_reference') then
    raise exception 'A repeated claim must preserve the original provider reference: first %, repeated %',v_first,v_repeat;
  end if;
end
$claims$;

-- An AAL1 administrator and an inactive device session must not claim refunds.
do $auth_guards$
begin
  perform set_config('request.jwt.claims','{"aal":"aal1","sub":"00000000-0000-0000-0000-000000000099"}',false);
  begin
    perform public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000001');
    raise exception 'Expected AAL1 refund claim to be rejected';
  exception when insufficient_privilege then
    null;
  end;

  perform set_config('request.jwt.claims','{"aal":"aal2","sub":"00000000-0000-0000-0000-000000000099"}',false);
  perform set_config('request.jwt.claim.session_active','false',false);
  begin
    perform public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000001');
    raise exception 'Expected inactive-session refund claim to be rejected';
  exception when insufficient_privilege then
    null;
  end;
  perform set_config('request.jwt.claim.session_active','true',false);
end
$auth_guards$;

-- Verify the claim transitions while running as the fixture owner, not the restricted client role.
reset role;
do $persisted_state$
begin
  if (select status from public.trip_refund_requests where id='00000000-0000-0000-0000-000000000001') <> 'processing' then
    raise exception 'Existing provider refund ID must transition approved request to processing';
  end if;
  if (select status from public.trip_refund_requests where id='00000000-0000-0000-0000-000000000004') <> 'processing' then
    raise exception 'Existing provider refund reference must transition approved request to processing';
  end if;
end
$persisted_state$;

-- A request larger than the remaining refundable balance must fail closed.
insert into public.trip_payment_attempts(
  id,booking_id,payer_id,provider,provider_reference,idempotency_key,amount,currency,status,amount_refunded
) values (
 '00000000-0000-0000-0000-000000000094','00000000-0000-0000-0000-000000000084',
 '00000000-0000-0000-0000-000000000099','paystack','TIMOVO_TEST_CHARGE_94','test-refund-93',1000,'NGN','partially_refunded',800
);
insert into public.trip_refund_requests(id,payment_attempt_id,amount,passenger_reason,status,provider_refund_id)
values ('00000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000094',250,'synthetic exceeds remaining balance','approved',null);

set role authenticated;
do $balance_guard$
begin
  begin
    perform public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000003');
    raise exception 'Expected refund above remaining balance to be rejected';
  exception when others then
    if sqlerrm = 'Expected refund above remaining balance to be rejected' then raise; end if;
    if sqlerrm not like '%exceeds remaining paid amount%' then raise; end if;
  end;
end
$balance_guard$;

reset role;
select 'PASS: refund claims are single-use, provider-ID and repeat calls reconcile only, and MFA/session/balance guards hold' as test_result;
