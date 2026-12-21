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
\endif

\if :{?verify_only}
do $$
declare
  v_user uuid := '11111111-1111-4111-8111-111111111111';
  v_other uuid := '22222222-2222-4222-8222-222222222222';
  v_count integer;
begin
  if (select enabled from public.passenger_rewards_program where id=1) is distinct from false then
    raise exception 'Rewards programme must remain disabled';
  end if;

  insert into auth.users(id) values (v_user),(v_other);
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

  if has_table_privilege('authenticated','public.passenger_rewards_ledger','INSERT') then
    raise exception 'Authenticated must not be able to insert ledger rows';
  end if;
  if has_table_privilege('authenticated','public.passenger_rewards_accounts','UPDATE') then
    raise exception 'Authenticated must not be able to update rewards accounts';
  end if;
end $$;
\endif
