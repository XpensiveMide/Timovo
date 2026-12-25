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

create table public.admin_users(user_id uuid primary key);
create table public.trip_refund_requests (
  id uuid primary key,
  payment_attempt_id uuid not null references public.trip_payment_attempts(id),
  amount numeric(12,2) not null,
  passenger_reason text,
  status text not null,
  provider_refund_id text,
  provider_refund_reference text,
  provider_status text,
  updated_at timestamptz not null default now()
);

insert into public.admin_users(user_id)
values ('00000000-0000-0000-0000-000000000099');

insert into public.trip_payment_attempts(
  id,booking_id,payer_id,provider,provider_reference,idempotency_key,amount,currency,status
) values
 ('00000000-0000-0000-0000-000000000091','00000000-0000-0000-0000-000000000081','00000000-0000-0000-0000-000000000099','paystack','TIMOVO_TEST_CHARGE_91','test-refund-91',1000,'NGN','succeeded'),
 ('00000000-0000-0000-0000-000000000092','00000000-0000-0000-0000-000000000082','00000000-0000-0000-0000-000000000099','paystack','TIMOVO_TEST_CHARGE_92','test-refund-92',1000,'NGN','succeeded');

insert into public.trip_refund_requests(id,payment_attempt_id,amount,passenger_reason,status,provider_refund_id)
values
 ('00000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000091',250,'synthetic existing provider ID','approved','paystack-refund-existing-1'),
 ('00000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000092',250,'synthetic first submission','approved',null);

\i supabase/migrations/20261225280000_reconcile_existing_paystack_refund_ids.sql

set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000099',false);
select set_config('request.jwt.claims','{"aal":"aal2","sub":"00000000-0000-0000-0000-000000000099"}',false);
select set_config('request.jwt.claim.session_active','true',false);

do $claims$
declare
  v_existing jsonb;
  v_first jsonb;
  v_status text;
begin
  v_existing := public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000001');
  if v_existing->>'action' <> 'reconcile' or v_existing->>'request_status' <> 'processing' then
    raise exception 'Existing provider refund ID must return lookup-only processing claim: %',v_existing;
  end if;
  if v_existing->>'refund_reference' <> 'TIMOVO_REFUND_00000000000000000000000000000001' then
    raise exception 'Stable refund reference missing from reconciliation claim: %',v_existing;
  end if;
  select status into v_status from public.trip_refund_requests
    where id='00000000-0000-0000-0000-000000000001';
  if v_status <> 'processing' then raise exception 'Existing provider refund ID was not moved into processing'; end if;

  v_first := public.admin_claim_trip_refund_submission('00000000-0000-0000-0000-000000000002');
  if v_first->>'action' <> 'submit' or v_first->>'request_status' <> 'processing' then
    raise exception 'A first approved refund must be atomically claimed for submission: %',v_first;
  end if;
end
$claims$;

reset role;
select 'PASS: existing provider refund IDs are reconciliation-only; first approved claims transition once to processing' as test_result;
