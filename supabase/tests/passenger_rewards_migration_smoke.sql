-- Disposable PostgreSQL fixture and behavioral checks for the rewards migration.
\if :{?verify_only}
\else
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
create schema auth;
create schema private;
create table auth.users (id uuid primary key);
create table public.bookings (id uuid primary key);
create table public.trip_payment_attempts (
  id uuid primary key,
  booking_id uuid not null references public.bookings(id) on delete restrict,
  payer_id uuid not null references auth.users(id) on delete restrict,
  provider text,
  provider_reference text,
  idempotency_key text not null unique,
  amount numeric not null check (amount >= 100),
  currency text not null default 'NGN' check (currency = 'NGN'),
  status text not null default 'created'
    check (status in ('created','pending','succeeded','failed','cancelled','partially_refunded','refunded')),
  amount_refunded numeric not null default 0 check (amount_refunded >= 0 and amount_refunded <= amount),
  refunded_at timestamptz,
  refunds_synced_at timestamptz,
  updated_at timestamptz not null default now()
);
create function auth.uid() returns uuid
language sql stable
as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
create function private.timovo_session_is_active() returns boolean
language sql stable
as $$ select coalesce(current_setting('test.session_active', true), 'false') = 'true' $$;
grant usage on schema auth, private to authenticated;
grant execute on function auth.uid() to authenticated;
grant execute on function private.timovo_session_is_active() to authenticated;
\endif

\if :{?verify_only}
do $$
declare
  v_user uuid := '11111111-1111-4111-8111-111111111111';
  v_other uuid := '22222222-2222-4222-8222-222222222222';
  v_booking uuid := '33333333-3333-4333-8333-333333333333';
  v_result jsonb;
begin
  if (select enabled from public.passenger_rewards_program where id=1) is distinct from false then
    raise exception 'Rewards programme must remain disabled';
  end if;

  insert into auth.users(id) values (v_user),(v_other);
  insert into public.bookings(id) values (v_booking);
  insert into public.passenger_rewards_accounts(passenger_id,points_balance)
    values (v_user,0),(v_other,0);
  insert into public.passenger_rewards_ledger(passenger_id,entry_type,points_delta,idempotency_key,description)
    values (v_user,'welcome',10,'smoke-test-entry-0001','Smoke test entry');

  begin
    update public.passenger_rewards_ledger set description='tampered'
      where idempotency_key='smoke-test-entry-0001';
    raise exception 'Ledger UPDATE unexpectedly succeeded';
  exception when others then
    if sqlerrm = 'Ledger UPDATE unexpectedly succeeded' then raise; end if;
  end;

  begin
    delete from public.passenger_rewards_ledger where idempotency_key='smoke-test-entry-0001';
    raise exception 'Ledger DELETE unexpectedly succeeded';
  exception when others then
    if sqlerrm = 'Ledger DELETE unexpectedly succeeded' then raise; end if;
  end;

  if (select count(*) from public.passenger_rewards_ledger where idempotency_key='smoke-test-entry-0001') <> 1 then
    raise exception 'Ledger row should remain after rejected mutations';
  end if;

  begin
    insert into public.passenger_rewards_ledger(passenger_id,entry_type,points_delta,idempotency_key,description)
      values (v_user,'welcome',10,'smoke-test-entry-0001','Duplicate key');
    raise exception 'Duplicate idempotency key unexpectedly succeeded';
  exception when unique_violation then
    null;
  end;

  insert into public.passenger_rewards_ledger(passenger_id,entry_type,points_delta,booking_id,idempotency_key,description)
    values (v_user,'trip_earned',25,v_booking,'smoke-trip-award-0001','Test trip award');

  begin
    insert into public.passenger_rewards_ledger(passenger_id,entry_type,points_delta,booking_id,idempotency_key,description)
      values (v_user,'trip_earned',25,v_booking,'smoke-trip-award-0002','Duplicate trip award');
    raise exception 'Second trip-earned award for the same booking unexpectedly succeeded';
  exception when unique_violation then
    null;
  end;

  if (select count(*) from public.passenger_rewards_ledger where booking_id=v_booking and entry_type='trip_earned') <> 1 then
    raise exception 'A booking must have at most one trip-earned ledger entry';
  end if;

  if has_table_privilege('authenticated','public.passenger_rewards_ledger','INSERT') then
    raise exception 'Authenticated must not be able to insert ledger rows';
  end if;
  if has_table_privilege('authenticated','public.passenger_rewards_accounts','UPDATE') then
    raise exception 'Authenticated must not be able to update rewards accounts';
  end if;
  if has_table_privilege('service_role','public.passenger_rewards_ledger','UPDATE') then
    raise exception 'Service role must not be able to update immutable ledger rows';
  end if;
  if has_table_privilege('service_role','public.passenger_rewards_ledger','DELETE') then
    raise exception 'Service role must not be able to delete immutable ledger rows';
  end if;
  if has_table_privilege('service_role','public.passenger_rewards_ledger','TRUNCATE') then
    raise exception 'Service role must not be able to truncate the immutable ledger';
  end if;

  if to_regclass('private.paystack_refund_reconciliation_snapshots') is null then
    raise exception 'Private Paystack cumulative refund snapshot history table is missing';
  end if;
  if not (select relrowsecurity from pg_class where oid = 'private.paystack_refund_reconciliation_snapshots'::regclass) then
    raise exception 'Paystack refund snapshot history must have RLS enabled';
  end if;
  if has_table_privilege('anon','private.paystack_refund_reconciliation_snapshots','SELECT')
    or has_table_privilege('authenticated','private.paystack_refund_reconciliation_snapshots','SELECT') then
    raise exception 'Browser roles must not read private Paystack refund snapshots';
  end if;
  if has_table_privilege('service_role','private.paystack_refund_reconciliation_snapshots','INSERT')
    or has_table_privilege('service_role','private.paystack_refund_reconciliation_snapshots','UPDATE')
    or has_table_privilege('service_role','private.paystack_refund_reconciliation_snapshots','DELETE')
    or has_table_privilege('service_role','private.paystack_refund_reconciliation_snapshots','TRUNCATE') then
    raise exception 'Service role must not directly mutate private Paystack refund snapshots';
  end if;
  if position('paystack_refund_reconciliation_snapshots' in
    pg_get_functiondef('public.reconcile_paystack_refund_totals(text,bigint,text,timestamp with time zone)'::regprocedure)) = 0 then
    raise exception 'Trusted Paystack reconciliation RPC must append cumulative snapshots';
  end if;
  if not exists (
    select 1 from information_schema.columns
    where table_schema='private' and table_name='paystack_refund_reconciliation_snapshots'
      and column_name='observed_at'
  ) or exists (
    select 1 from information_schema.columns
    where table_schema='private' and table_name='paystack_refund_reconciliation_snapshots'
      and column_name='provider_updated_at'
  ) then
    raise exception 'Refund snapshot history must use observation time, not individual refund updatedAt';
  end if;

  if not has_function_privilege('service_role',
    'public.reconcile_paystack_refund_totals(text,bigint,text,timestamp with time zone)','EXECUTE') then
    raise exception 'Service role must execute Paystack reconciliation RPC';
  end if;
  if has_function_privilege('authenticated',
    'public.reconcile_paystack_refund_totals(text,bigint,text,timestamp with time zone)','EXECUTE') then
    raise exception 'Authenticated users must not execute Paystack reconciliation RPC';
  end if;

  -- Exercise the trusted reconciliation RPC with disposable fixture records.
  insert into public.trip_payment_attempts (
    id, booking_id, payer_id, provider, provider_reference,
    idempotency_key, amount, currency, status
  ) values (
    '44444444-4444-4444-8444-444444444444',
    v_booking,
    v_user,
    'paystack',
    'smoke-paystack-refund-snapshot-0001',
    'smoke-payment-attempt-0001',
    100,
    'NGN',
    'succeeded'
  );

  perform set_config('request.jwt.claim.role','service_role',true);

  -- First partial refund is accepted and recorded.
  v_result := public.reconcile_paystack_refund_totals(
    'smoke-paystack-refund-snapshot-0001',2500,'NGN','2026-01-01T10:00:00Z'
  );
  if (v_result->>'applied')::boolean is distinct from true
    or (v_result->>'status') is distinct from 'partially_refunded' then
    raise exception 'First partial refund snapshot was not accepted correctly: %', v_result;
  end if;

  -- Identical retry must not duplicate the snapshot.
  v_result := public.reconcile_paystack_refund_totals(
    'smoke-paystack-refund-snapshot-0001',2500,'NGN','2026-01-01T10:00:00Z'
  );
  if (select count(*) from private.paystack_refund_reconciliation_snapshots
      where payment_attempt_id='44444444-4444-4444-8444-444444444444') <> 1 then
    raise exception 'Identical refund retry created a duplicate snapshot';
  end if;

  -- Older observation timestamp must be ignored and must not append history.
  v_result := public.reconcile_paystack_refund_totals(
    'smoke-paystack-refund-snapshot-0001',2000,'NGN','2025-12-31T10:00:00Z'
  );
  if (v_result->>'stale')::boolean is distinct from true
    or (select count(*) from private.paystack_refund_reconciliation_snapshots
        where payment_attempt_id='44444444-4444-4444-8444-444444444444') <> 1 then
    raise exception 'Stale refund snapshot was not ignored';
  end if;

  -- Same timestamp with a different aggregate must fail closed.
  begin
    perform public.reconcile_paystack_refund_totals(
      'smoke-paystack-refund-snapshot-0001',3000,'NGN','2026-01-01T10:00:00Z'
    );
    raise exception 'Conflicting same-timestamp refund snapshot unexpectedly succeeded';
  exception when others then
    if sqlerrm = 'Conflicting same-timestamp refund snapshot unexpectedly succeeded' then raise; end if;
    if position('Conflicting refund totals' in sqlerrm) = 0 then raise; end if;
  end;

  -- A later observation may report a changed cumulative total even if no
  -- individual refund record's updatedAt advanced.
  v_result := public.reconcile_paystack_refund_totals(
    'smoke-paystack-refund-snapshot-0001',3000,'NGN','2026-01-01T10:01:00Z'
  );
  if (v_result->>'applied')::boolean is distinct from true
    or (select amount_refunded from public.trip_payment_attempts
        where id='44444444-4444-4444-8444-444444444444') <> 30 then
    raise exception 'A later observation of a changed cumulative total was not accepted';
  end if;

  -- A later complete refund is accepted and creates another cumulative snapshot.
  v_result := public.reconcile_paystack_refund_totals(
    'smoke-paystack-refund-snapshot-0001',10000,'NGN','2026-01-02T10:00:00Z'
  );
  if (v_result->>'status') is distinct from 'refunded'
    or (select amount_refunded from public.trip_payment_attempts
        where id='44444444-4444-4444-8444-444444444444') <> 100
    or (select count(*) from private.paystack_refund_reconciliation_snapshots
        where payment_attempt_id='44444444-4444-4444-8444-444444444444') <> 3 then
    raise exception 'Full refund snapshot was not applied and preserved correctly';
  end if;

  -- Refunds above the original payment must fail without changing history.
  begin
    perform public.reconcile_paystack_refund_totals(
      'smoke-paystack-refund-snapshot-0001',10001,'NGN','2026-01-03T10:00:00Z'
    );
    raise exception 'Refund above original payment unexpectedly succeeded';
  exception when others then
    if sqlerrm = 'Refund above original payment unexpectedly succeeded' then raise; end if;
    if position('Refund aggregate exceeds original payment amount' in sqlerrm) = 0 then raise; end if;
  end;

  if (select count(*) from private.paystack_refund_reconciliation_snapshots
      where payment_attempt_id='44444444-4444-4444-8444-444444444444') <> 3 then
    raise exception 'Rejected refund aggregate unexpectedly changed snapshot history';
  end if;
end $$;

set role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
select set_config('test.session_active','true',false);
do $$
begin
  if (select count(*) from public.passenger_rewards_accounts) <> 1 then
    raise exception 'Passenger must see exactly their own rewards account';
  end if;
  if (select count(*) from public.passenger_rewards_ledger) <> 2 then
    raise exception 'Passenger must see only their own ledger entries';
  end if;
end $$;

select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',false);
do $$
begin
  if (select count(*) from public.passenger_rewards_accounts) <> 1 then
    raise exception 'Second passenger must see only their own rewards account';
  end if;
  if (select count(*) from public.passenger_rewards_ledger) <> 0 then
    raise exception 'Second passenger must not see another passenger ledger';
  end if;
end $$;

select set_config('test.session_active','false',false);
do $$
begin
  if (select count(*) from public.passenger_rewards_accounts) <> 0 then
    raise exception 'Inactive session must not read rewards account';
  end if;
  if (select count(*) from public.passenger_rewards_ledger) <> 0 then
    raise exception 'Inactive session must not read rewards ledger';
  end if;
end $$;
reset role;
\endif
