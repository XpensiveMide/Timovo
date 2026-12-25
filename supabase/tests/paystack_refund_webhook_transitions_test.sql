\set ON_ERROR_STOP on

-- Isolated fixture for the atomic Paystack refund webhook transition RPC.
create schema if not exists auth;
create or replace function auth.role() returns text
language sql stable as $$ select current_setting('request.jwt.claim.role', true) $$;

create table public.trip_refund_requests (
  id uuid primary key,
  payment_attempt_id uuid not null,
  status text not null,
  provider_status text,
  provider_refund_id text,
  provider_refund_reference text,
  processed_at timestamptz,
  updated_at timestamptz not null default now()
);

insert into public.trip_refund_requests(id,payment_attempt_id,status)
values
 ('00000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000011','processing'),
 ('00000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000012','failed'),
 ('00000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000013','processed');

\set ON_ERROR_STOP on
\i supabase/migrations/20261225250000_atomic_paystack_refund_webhook_transitions.sql

-- Anonymous/authenticated callers cannot execute the privileged RPC.
do $permissions$
begin
  if has_function_privilege('authenticated',
    'public.apply_verified_paystack_refund_event(uuid,text,text,text,text,timestamptz)','EXECUTE') then
    raise exception 'authenticated role must not execute refund webhook transition';
  end if;
  if not has_function_privilege('service_role',
    'public.apply_verified_paystack_refund_event(uuid,text,text,text,text,timestamptz)','EXECUTE') then
    raise exception 'service_role must execute refund webhook transition';
  end if;
end
$permissions$;

set role service_role;
select set_config('request.jwt.claim.role','service_role',false);

do $transitions$
declare v_result text;
begin
  v_result := public.apply_verified_paystack_refund_event(
    '00000000-0000-0000-0000-000000000001','pending','pending',null,'refund-ref-1',null);
  if v_result <> 'stale' then raise exception 'pending event must not roll processing backwards: %',v_result; end if;

  v_result := public.apply_verified_paystack_refund_event(
    '00000000-0000-0000-0000-000000000001','needs_attention','needs_attention','rid-1','refund-ref-1',null);
  if v_result <> 'updated' then raise exception 'processing -> needs_attention should update: %',v_result; end if;

  v_result := public.apply_verified_paystack_refund_event(
    '00000000-0000-0000-0000-000000000001','processing','processing','rid-1','refund-ref-1',null);
  if v_result <> 'updated' then raise exception 'needs_attention -> processing should update: %',v_result; end if;

  v_result := public.apply_verified_paystack_refund_event(
    '00000000-0000-0000-0000-000000000001','processed','processed','rid-1','refund-ref-1',now());
  if v_result <> 'updated' then raise exception 'verified processed event should update: %',v_result; end if;

  v_result := public.apply_verified_paystack_refund_event(
    '00000000-0000-0000-0000-000000000001','failed','failed','rid-1','refund-ref-1',null);
  if v_result <> 'unchanged' then raise exception 'processed state must remain terminal: %',v_result; end if;

  v_result := public.apply_verified_paystack_refund_event(
    '00000000-0000-0000-0000-000000000002','processed','processed',null,null,now());
  if v_result <> 'updated' then raise exception 'late provider success after local failure must reconcile: %',v_result; end if;

  v_result := public.apply_verified_paystack_refund_event(
    '00000000-0000-0000-0000-000000000003','processed','processed',null,null,now());
  if v_result <> 'unchanged' then raise exception 'duplicate processed event must be idempotent: %',v_result; end if;
end
$transitions$;

reset role;

do $final_state$
declare v_status text;
begin
  select status into v_status from public.trip_refund_requests
   where id='00000000-0000-0000-0000-000000000001';
  if v_status <> 'processed' then raise exception 'terminal processed state was overwritten: %',v_status; end if;
end
$final_state$;

select 'PASS: atomic refund webhook transitions, stale-event rejection, terminal-state protection and service-role grants' as test_result;
