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
