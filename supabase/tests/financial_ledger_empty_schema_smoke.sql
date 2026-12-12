\set ON_ERROR_STOP on

-- This smoke test deliberately inserts no users, drivers, vehicles, bookings,
-- payment attempts or payout requests. It validates the empty-schema migration,
-- function entry paths, and least-privilege grants only.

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
