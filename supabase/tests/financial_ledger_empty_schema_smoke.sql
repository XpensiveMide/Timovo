\set ON_ERROR_STOP on

-- This smoke test deliberately inserts no users, drivers, vehicles, bookings,
-- payment attempts or payout requests. It validates the empty-schema migration,
-- function entry paths, and least-privilege grants only.

-- The Realtime migration is applied twice by CI. Existing publication members
-- must remain present and each required table must appear exactly once.
do $vehicle_realtime_publication$
declare
  document_membership integer;
  vehicle_membership integer;
begin
  select count(*) into document_membership
    from pg_publication_tables
   where pubname = 'supabase_realtime'
     and schemaname = 'public'
     and tablename = 'vehicle_verification_documents';

  select count(*) into vehicle_membership
    from pg_publication_tables
   where pubname = 'supabase_realtime'
     and schemaname = 'public'
     and tablename = 'vehicles';

  if document_membership <> 1 then
    raise exception 'Existing vehicle document Realtime membership was not preserved';
  end if;
  if vehicle_membership <> 1 then
    raise exception 'Vehicle Realtime membership was not added exactly once';
  end if;
end
$vehicle_realtime_publication$;


do $migration_smoke$
begin
  perform public.timovo_reconcile_trip_financials(gen_random_uuid());
end
$migration_smoke$;

do $journal_validation$
begin
  begin
    perform public.timovo_post_financial_journal(
      'smoke-invalid-journal-key',
      'payment_collected',
      gen_random_uuid(),
      gen_random_uuid(),
      '[]'::jsonb
    );
    raise exception 'Expected an empty journal batch to be rejected';
  exception when others then
    if sqlerrm = 'Expected an empty journal batch to be rejected' then
      raise;
    end if;
    if sqlerrm <> 'Financial journal is invalid or unbalanced.' then
      raise;
    end if;
  end;
end
$journal_validation$;

select set_config('request.jwt.claim.role','service_role',false);

do $payout_validation$
begin
  begin
    perform public.timovo_request_driver_payout(
      null,0,null,'smoke-invalid-payout-key'
    );
    raise exception 'Expected invalid payout request to be rejected';
  exception when others then
    if sqlerrm = 'Expected invalid payout request to be rejected' then
      raise;
    end if;
    if sqlerrm <> 'Invalid driver payout request' then
      raise;
    end if;
  end;
end
$payout_validation$;

set role authenticated;
select set_config('request.jwt.claim.role','authenticated',false);

do $admin_mfa_guards$
begin
  begin
    perform public.admin_list_timovo_payout_queue(10);
    raise exception 'Expected admin queue to require MFA';
  exception when others then
    if sqlerrm = 'Expected admin queue to require MFA' then
      raise;
    end if;
    if sqlerrm <> 'Admin fixture only' then
      raise;
    end if;
  end;

  begin
    perform public.admin_review_timovo_driver_payout(
      null,'approve',null
    );
    raise exception 'Expected payout review to require MFA';
  exception when others then
    if sqlerrm = 'Expected payout review to require MFA' then
      raise;
    end if;
    if sqlerrm <> 'Admin fixture only' then
      raise;
    end if;
  end;
end
$admin_mfa_guards$;

reset role;
select set_config('request.jwt.claim.role','service_role',false);

do $permissions$
begin
  if has_function_privilege(
    'authenticated',
    'public.timovo_reconcile_trip_financials(uuid)',
    'EXECUTE'
  ) then
    raise exception 'Authenticated users must not execute settlement reconciliation';
  end if;
  if not has_function_privilege(
    'service_role',
    'public.timovo_reconcile_trip_financials(uuid)',
    'EXECUTE'
  ) then
    raise exception 'Service role must execute settlement reconciliation';
  end if;
  if has_function_privilege(
    'authenticated',
    'public.timovo_request_driver_payout(uuid,bigint,text,text)',
    'EXECUTE'
  ) then
    raise exception 'Authenticated users must not create privileged payout requests';
  end if;
  if not has_function_privilege(
    'service_role',
    'public.timovo_request_driver_payout(uuid,bigint,text,text)',
    'EXECUTE'
  ) then
    raise exception 'Service role must execute the payout request routine';
  end if;
  if has_table_privilege('authenticated','public.timovo_trip_settlements','SELECT')
     or has_table_privilege('authenticated','public.timovo_financial_ledger_entries','SELECT')
     or has_table_privilege('authenticated','public.timovo_driver_payout_requests','SELECT')
     or has_table_privilege('authenticated','public.timovo_financial_admin_audit','SELECT')
     or has_table_privilege('authenticated','public.timovo_driver_payout_bank_accounts','SELECT')
     or has_table_privilege('authenticated','public.timovo_driver_payout_bank_accounts','INSERT')
     or has_table_privilege('authenticated','public.timovo_driver_payout_bank_accounts','UPDATE') then
    raise exception 'Authenticated users must not read private financial tables directly';
  end if;
  if has_function_privilege(
    'authenticated',
    'public.timovo_get_driver_payout_summary(uuid)',
    'EXECUTE'
  ) or not has_function_privilege(
    'service_role',
    'public.timovo_get_driver_payout_summary(uuid)',
    'EXECUTE'
  ) then
    raise exception 'Driver payout summary must be service-role only';
  end if;
  if not has_table_privilege('service_role','public.timovo_driver_payout_bank_accounts','INSERT')
     or not has_table_privilege('service_role','public.timovo_driver_payout_bank_accounts','UPDATE') then
    raise exception 'Service role must maintain verified recipient references';
  end if;
  if not has_function_privilege(
    'authenticated',
    'public.admin_list_timovo_payout_queue(integer)',
    'EXECUTE'
  ) or not has_function_privilege(
    'authenticated',
    'public.admin_review_timovo_driver_payout(uuid,text,text)',
    'EXECUTE'
  ) then
    raise exception 'Authenticated role must reach admin RPCs, which enforce MFA internally';
  end if;
  if has_function_privilege(
    'anon',
    'public.admin_review_timovo_driver_payout(uuid,text,text)',
    'EXECUTE'
  ) then
    raise exception 'Anonymous role must not execute admin payout review';
  end if;
end
$permissions$;

select 'PASS: empty-schema settlement migration, function guards, and private financial grants' as test_result;


-- Server-side signup consent enforcement: all cases run only in this disposable DB.
do $signup_disabled$
begin
  begin
    insert into auth.users(id,raw_user_meta_data)
    values (gen_random_uuid(),'{"timovo_consent":{"age_confirmed":true,"terms_accepted":true,"terms_version":"1.0","privacy_version":"1.0"}}'::jsonb);
    raise exception 'Expected signup to remain disabled by default';
  exception when check_violation then
    null;
  end;
end
$signup_disabled$;

update public.timovo_signup_policy_settings
   set registration_enabled=true,terms_version='1.0',privacy_version='1.0'
 where singleton=true;

do $signup_rejects_invalid_consent$
declare
  test_metadata jsonb;
begin
  foreach test_metadata in array array[
    '{}'::jsonb,
    '{"timovo_consent":{"age_confirmed":true,"terms_accepted":true,"terms_version":"0.1-draft","privacy_version":"1.0"}}'::jsonb,
    '{"timovo_consent":{"age_confirmed":true,"terms_accepted":true,"terms_version":"1.0","privacy_version":"1.0","marketing_opt_in":"yes"}}'::jsonb
  ] loop
    begin
      insert into auth.users(id,raw_user_meta_data)
      values (gen_random_uuid(),test_metadata);
      raise exception 'Expected invalid signup consent to be rejected';
    exception when check_violation then
      null;
    end;
  end loop;
end
$signup_rejects_invalid_consent$;

insert into auth.users(id,raw_user_meta_data)
values (
  gen_random_uuid(),
  '{"timovo_consent":{"age_confirmed":true,"terms_accepted":true,"terms_version":"1.0","privacy_version":"1.0","marketing_opt_in":false}}'::jsonb
);

do $signup_permissions$
begin
  if has_table_privilege('anon','public.timovo_signup_policy_settings','SELECT')
     or has_table_privilege('authenticated','public.timovo_signup_policy_settings','SELECT')
     or has_table_privilege('authenticated','public.timovo_signup_policy_settings','UPDATE') then
    raise exception 'Public and authenticated roles must not access signup policy settings';
  end if;
  if not has_table_privilege('service_role','public.timovo_signup_policy_settings','UPDATE') then
    raise exception 'Service role must be able to configure final policy versions';
  end if;
end
$signup_permissions$;

select 'PASS: server-side signup consent remains closed by default and rejects missing or stale consent' as consent_test_result;

-- A deletion request cannot be labelled completed before the separate deletion workflow runs.
do $deletion_request_guard$
declare
  test_user uuid := gen_random_uuid();
  test_request uuid := gen_random_uuid();
begin
  insert into auth.users(id,raw_user_meta_data)
  values (
    test_user,
    '{"timovo_consent":{"age_confirmed":true,"terms_accepted":true,"terms_version":"1.0","privacy_version":"1.0"}}'::jsonb
  );
  insert into public.timovo_privacy_requests(id,user_id,request_type,status)
  values (test_request,test_user,'account_deletion','under_review');

  begin
    update public.timovo_privacy_requests
       set status='completed'
     where id=test_request;
    raise exception 'Expected premature account-deletion completion to be rejected';
  exception when check_violation then
    null;
  end;

  update public.timovo_privacy_requests
     set status='under_review'
   where id=test_request;
  delete from auth.users where id=test_user;
end
$deletion_request_guard$;

select 'PASS: account deletion requests cannot be marked completed before deletion' as privacy_deletion_test_result;
