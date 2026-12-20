\set ON_ERROR_STOP on

insert into public.trip_payment_attempts (
  booking_id, payer_id, provider, provider_reference, idempotency_key,
  amount, currency, status, paid_at
) values (
  gen_random_uuid(), gen_random_uuid(), 'paystack', 'test_refund_ref_001',
  'test_refund_idem_001', 1000.00, 'NGN', 'succeeded', now()
);

-- Simulate the webhook's conditional charge-success update. The first delivery
-- transitions created -> succeeded; duplicate delivery updates zero rows.
insert into public.trip_payment_attempts (
  booking_id, payer_id, provider, provider_reference, idempotency_key,
  amount, currency, status
) values (
  gen_random_uuid(), gen_random_uuid(), 'paystack', 'test_charge_ref_001',
  'test_charge_idem_001', 1500.00, 'NGN', 'created'
);

do $charge_test$
declare
  v_updated integer;
  v_status text;
begin
  update public.trip_payment_attempts
  set status = 'succeeded', paid_at = now(), failure_code = null, updated_at = now()
  where provider = 'paystack'
    and provider_reference = 'test_charge_ref_001'
    and status in ('created','pending');
  get diagnostics v_updated = row_count;
  if v_updated <> 1 then
    raise exception 'First charge-success delivery should update exactly one row, got %', v_updated;
  end if;

  update public.trip_payment_attempts
  set status = 'succeeded', paid_at = now(), failure_code = null, updated_at = now()
  where provider = 'paystack'
    and provider_reference = 'test_charge_ref_001'
    and status in ('created','pending');
  get diagnostics v_updated = row_count;
  if v_updated <> 0 then
    raise exception 'Duplicate charge-success delivery must update zero rows, got %', v_updated;
  end if;

  select status into v_status
  from public.trip_payment_attempts
  where provider_reference = 'test_charge_ref_001';
  if v_status <> 'succeeded' then
    raise exception 'Duplicate delivery changed confirmed payment state: %', v_status;
  end if;
end
$charge_test$;

-- A failed/cancelled attempt must not be promoted by a success update intended
-- only for created/pending attempts.
insert into public.trip_payment_attempts (
  booking_id, payer_id, provider, provider_reference, idempotency_key,
  amount, currency, status, failure_code
) values (
  gen_random_uuid(), gen_random_uuid(), 'paystack', 'test_charge_ref_failed',
  'test_charge_idem_failed', 1500.00, 'NGN', 'failed', 'provider_failed'
);

do $failed_test$
declare
  v_updated integer;
  v_status text;
begin
  update public.trip_payment_attempts
  set status = 'succeeded', paid_at = now(), failure_code = null
  where provider = 'paystack'
    and provider_reference = 'test_charge_ref_failed'
    and status in ('created','pending');
  get diagnostics v_updated = row_count;
  select status into v_status from public.trip_payment_attempts
  where provider_reference = 'test_charge_ref_failed';
  if v_updated <> 0 or v_status <> 'failed' then
    raise exception 'Non-pending payment state was incorrectly promoted';
  end if;
end
$failed_test$;


set role service_role;
select set_config('request.jwt.claim.role', 'service_role', false);


-- First partial refund snapshot, duplicate delivery, and stale snapshot are asserted.
do $test$
declare
  v_result jsonb;
begin
  v_result := public.reconcile_paystack_refund_totals(
    'test_refund_ref_001', 25000, 'NGN', '2026-12-10T10:00:00Z'
  );
  if v_result->>'applied' <> 'true' or v_result->>'status' <> 'partially_refunded'
    or (v_result->>'amount_refunded')::numeric <> 250.00 then
    raise exception 'Unexpected first partial refund result: %', v_result;
  end if;

  v_result := public.reconcile_paystack_refund_totals(
    'test_refund_ref_001', 25000, 'NGN', '2026-12-10T10:00:00Z'
  );
  if v_result->>'applied' <> 'true' then
    raise exception 'Duplicate provider snapshot was not safely idempotent: %', v_result;
  end if;

  v_result := public.reconcile_paystack_refund_totals(
    'test_refund_ref_001', 10000, 'NGN', '2026-12-10T09:59:00Z'
  );
  if v_result->>'stale' <> 'true' or v_result->>'applied' <> 'false' then
    raise exception 'Older provider snapshot was not rejected as stale: %', v_result;
  end if;
end
$test$;

-- Later cumulative total reaches the full original payment.
select public.reconcile_paystack_refund_totals(
  'test_refund_ref_001', 100000, 'NGN', '2026-12-10T10:05:00Z'
);

-- Invalid aggregate must fail closed.
do $$
begin
  begin
    perform public.reconcile_paystack_refund_totals(
      'test_refund_ref_001', 100001, 'NGN', '2026-12-10T10:06:00Z'
    );
    raise exception 'Expected over-refund aggregate to be rejected';
  exception when others then
    if sqlerrm = 'Expected over-refund aggregate to be rejected' then raise; end if;
  end;
end
$$;


-- Negative-path coverage for the privileged reconciliation RPC.
do $negative_cases$
begin
  begin
    perform public.reconcile_paystack_refund_totals(
      'test_refund_ref_001', 99000, 'NGN', '2026-12-10T10:05:00Z'
    );
    raise exception 'Expected conflicting same-timestamp total to be rejected';
  exception when others then
    if sqlerrm = 'Expected conflicting same-timestamp total to be rejected' then raise; end if;
  end;

  begin
    perform public.reconcile_paystack_refund_totals(
      'test_refund_ref_001', 25000, 'USD', '2026-12-10T10:03:00Z'
    );
    raise exception 'Expected non-NGN currency to be rejected';
  exception when others then
    if sqlerrm = 'Expected non-NGN currency to be rejected' then raise; end if;
  end;

  begin
    perform public.reconcile_paystack_refund_totals(
      'test_refund_ref_001', -1, 'NGN', '2026-12-10T10:03:00Z'
    );
    raise exception 'Expected negative refund total to be rejected';
  exception when others then
    if sqlerrm = 'Expected negative refund total to be rejected' then raise; end if;
  end;

  begin
    perform public.reconcile_paystack_refund_totals(
      'unknown_refund_reference', 100, 'NGN', '2026-12-10T10:03:00Z'
    );
    raise exception 'Expected unknown payment reference to be rejected';
  exception when others then
    if sqlerrm = 'Expected unknown payment reference to be rejected' then raise; end if;
  end;

  begin
    perform public.reconcile_paystack_refund_totals(
      'test_charge_ref_failed', 100, 'NGN', '2026-12-10T10:03:00Z'
    );
    raise exception 'Expected failed payment state to be rejected for refund';
  exception when others then
    if sqlerrm = 'Expected failed payment state to be rejected for refund' then raise; end if;
  end;
end
$negative_cases$;

reset role;

do $$
declare
  v_status text;
  v_amount numeric;
  v_synced timestamptz;
begin
  select status, amount_refunded, refunds_synced_at
  into v_status, v_amount, v_synced
  from public.trip_payment_attempts
  where provider_reference = 'test_refund_ref_001';

  if v_status <> 'refunded' then
    raise exception 'Expected refunded status, got %', v_status;
  end if;
  if v_amount <> 1000.00 then
    raise exception 'Expected cumulative refund 1000.00, got %', v_amount;
  end if;
  if v_synced <> '2026-12-10T10:05:00Z'::timestamptz then
    raise exception 'Expected newest provider timestamp, got %', v_synced;
  end if;
  if has_function_privilege(
    'authenticated',
    'public.reconcile_paystack_refund_totals(text,bigint,text,timestamptz)',
    'EXECUTE'
  ) then
    raise exception 'Authenticated role must not execute the reconciliation RPC';
  end if;
  if not has_function_privilege(
    'service_role',
    'public.reconcile_paystack_refund_totals(text,bigint,text,timestamptz)',
    'EXECUTE'
  ) then
    raise exception 'Service role must be able to execute the reconciliation RPC';
  end if;
end
$$;

select 'PASS: refund reconciliation idempotency, stale-snapshot protection, amount bounds, status mapping, and RPC grants' as test_result;


-- Single-use administrator refund submission claim: the same request must not
-- return a second Paystack POST payload after its first claim.
do $claim_test$
declare
  v_admin uuid := gen_random_uuid();
  v_payment uuid;
  v_request uuid := gen_random_uuid();
  v_claim jsonb;
  v_retry jsonb;
begin
  insert into public.admin_users(user_id) values (v_admin);
  insert into public.trip_payment_attempts (
    booking_id, payer_id, provider, provider_reference, idempotency_key,
    amount, currency, status, paid_at
  ) values (
    gen_random_uuid(), v_admin, 'paystack', 'claim_test_payment_ref',
    'claim_test_idem', 1000.00, 'NGN', 'succeeded', now()
  ) returning id into v_payment;

  insert into public.trip_refund_requests (
    id, payment_attempt_id, booking_id, passenger_id, amount,
    currency, passenger_reason, status
  ) values (
    v_request, v_payment, gen_random_uuid(), v_admin, 250.00,
    'NGN', 'Synthetic isolated test', 'approved'
  );

  perform set_config('request.jwt.claim.sub', v_admin::text, true);
  perform set_config('request.jwt.claim.aal', 'aal2', true);
  v_claim := public.admin_claim_trip_refund_submission(v_request);

  if v_claim->>'submission_allowed' <> 'true'
    or v_claim->>'refund_reference' <> 'TIMOVO_REFUND_' || replace(v_request::text, '-', '') then
    raise exception 'First claim did not return the expected one-time submission payload: %', v_claim;
  end if;

  v_retry := public.admin_claim_trip_refund_submission(v_request);
  if v_retry->>'submission_allowed' <> 'false'
    or v_retry->>'reconciliation_only' <> 'true'
    or v_retry->>'refund_reference' <> v_claim->>'refund_reference' then
    raise exception 'A repeated claim must return reference-only reconciliation details: %', v_retry;
  end if;

  if not exists (
    select 1 from public.trip_refund_requests
    where id = v_request and status = 'processing'
      and provider_refund_reference = 'TIMOVO_REFUND_' || replace(v_request::text, '-', '')
  ) then
    raise exception 'First claim did not persist processing state and stable provider reference';
  end if;
end
$claim_test$;

-- An already-processing request must never be claimed for a fresh provider POST.
do $processing_claim_test$
declare
  v_admin uuid := gen_random_uuid();
  v_payment uuid;
  v_request uuid := gen_random_uuid();
  v_claim jsonb;
begin
  insert into public.admin_users(user_id) values (v_admin);
  insert into public.trip_payment_attempts (
    booking_id, payer_id, provider, provider_reference, idempotency_key,
    amount, currency, status, paid_at
  ) values (
    gen_random_uuid(), v_admin, 'paystack', 'processing_claim_payment_ref',
    'processing_claim_idem', 1000.00, 'NGN', 'succeeded', now()
  ) returning id into v_payment;

  insert into public.trip_refund_requests (
    id, payment_attempt_id, booking_id, passenger_id, amount,
    currency, passenger_reason, status, provider_refund_reference
  ) values (
    v_request, v_payment, gen_random_uuid(), v_admin, 250.00,
    'NGN', 'Synthetic isolated test', 'processing',
    'TIMOVO_REFUND_' || replace(v_request::text, '-', '')
  );

  perform set_config('request.jwt.claim.sub', v_admin::text, true);
  perform set_config('request.jwt.claim.aal', 'aal2', true);
  v_claim := public.admin_claim_trip_refund_submission(v_request);
  if v_claim->>'submission_allowed' <> 'false'
    or v_claim->>'reconciliation_only' <> 'true' then
    raise exception 'Already-processing request must be reconciliation-only: %', v_claim;
  end if;
end
$processing_claim_test$;

-- MFA and admin allow-list checks remain mandatory.
do $claim_authorization_test$
declare
  v_payment uuid;
  v_request uuid := gen_random_uuid();
  v_rejected boolean := false;
begin
  insert into public.trip_payment_attempts (
    booking_id, payer_id, provider, provider_reference, idempotency_key,
    amount, currency, status, paid_at
  ) values (
    gen_random_uuid(), gen_random_uuid(), 'paystack', 'auth_claim_payment_ref',
    'auth_claim_idem', 1000.00, 'NGN', 'succeeded', now()
  ) returning id into v_payment;
  insert into public.trip_refund_requests (
    id, payment_attempt_id, booking_id, passenger_id, amount,
    currency, passenger_reason, status
  ) values (
    v_request, v_payment, gen_random_uuid(), gen_random_uuid(), 250.00,
    'NGN', 'Synthetic isolated test', 'approved'
  );

  perform set_config('request.jwt.claim.sub', gen_random_uuid()::text, true);
  perform set_config('request.jwt.claim.aal', 'aal2', true);
  begin
    perform public.admin_claim_trip_refund_submission(v_request);
  exception when others then
    v_rejected := true;
  end;
  if not v_rejected then raise exception 'Non-admin AAL2 user must be rejected'; end if;

  perform set_config('request.jwt.claim.aal', 'aal1', true);
  insert into public.admin_users(user_id)
  values (current_setting('request.jwt.claim.sub')::uuid);
  v_rejected := false;
  begin
    perform public.admin_claim_trip_refund_submission(v_request);
  exception when others then
    v_rejected := true;
  end;
  if not v_rejected then raise exception 'Admin AAL1 user must be rejected'; end if;
end
$claim_authorization_test$;

select 'PASS: single-use refund claims, reference-only retries, and admin MFA authorization' as claim_test_result;


-- Legacy in-flight rows from the previous claim function may not have a
-- persisted provider reference. They must be assigned the deterministic
-- reference and remain GET-only, never newly authorized for a POST.
do $legacy_processing_claim_test$
declare
  v_admin uuid := gen_random_uuid();
  v_payment uuid;
  v_request uuid := gen_random_uuid();
  v_claim jsonb;
begin
  insert into public.admin_users(user_id) values (v_admin);
  insert into public.trip_payment_attempts (
    booking_id, payer_id, provider, provider_reference, idempotency_key,
    amount, currency, status, paid_at
  ) values (
    gen_random_uuid(), v_admin, 'paystack', 'legacy_processing_payment_ref',
    'legacy_processing_idem', 1000.00, 'NGN', 'succeeded', now()
  ) returning id into v_payment;

  insert into public.trip_refund_requests (
    id, payment_attempt_id, booking_id, passenger_id, amount,
    currency, passenger_reason, status
  ) values (
    v_request, v_payment, gen_random_uuid(), v_admin, 250.00,
    'NGN', 'Legacy processing fixture', 'processing'
  );

  perform set_config('request.jwt.claim.sub', v_admin::text, true);
  perform set_config('request.jwt.claim.aal', 'aal2', true);
  v_claim := public.admin_claim_trip_refund_submission(v_request);

  if v_claim->>'submission_allowed' <> 'false'
    or v_claim->>'reconciliation_only' <> 'true'
    or v_claim->>'refund_reference' <> 'TIMOVO_REFUND_' || replace(v_request::text, '-', '') then
    raise exception 'Legacy processing request was not safely converted to reference-only recovery: %', v_claim;
  end if;

  if not exists (
    select 1 from public.trip_refund_requests
    where id = v_request
      and provider_refund_reference = 'TIMOVO_REFUND_' || replace(v_request::text, '-', '')
  ) then
    raise exception 'Legacy processing request did not persist its deterministic recovery reference';
  end if;
end
$legacy_processing_claim_test$;

select 'PASS: legacy in-flight refund requests are recovery-only' as legacy_claim_test_result;


-- Provider-pending refunds keep the same stable reference and remain lookup-only.
do $pending_claim_test$
declare
  v_admin uuid := gen_random_uuid();
  v_payment uuid;
  v_request uuid := gen_random_uuid();
  v_reference text;
  v_claim jsonb;
begin
  v_reference := 'TIMOVO_REFUND_' || replace(v_request::text, '-', '');
  insert into public.admin_users(user_id) values (v_admin);
  insert into public.trip_payment_attempts (
    booking_id, payer_id, provider, provider_reference, idempotency_key,
    amount, currency, status, paid_at
  ) values (
    gen_random_uuid(), v_admin, 'paystack', 'pending_claim_payment_ref',
    'pending_claim_idem', 1000.00, 'NGN', 'succeeded', now()
  ) returning id into v_payment;
  insert into public.trip_refund_requests (
    id, payment_attempt_id, booking_id, passenger_id, amount,
    currency, passenger_reason, status, provider_refund_reference
  ) values (
    v_request, v_payment, gen_random_uuid(), v_admin, 250.00,
    'NGN', 'Provider pending fixture', 'pending', v_reference
  );
  perform set_config('request.jwt.claim.sub', v_admin::text, true);
  perform set_config('request.jwt.claim.aal', 'aal2', true);
  v_claim := public.admin_claim_trip_refund_submission(v_request);
  if v_claim->>'submission_allowed' <> 'false'
    or v_claim->>'reconciliation_only' <> 'true'
    or v_claim->>'refund_reference' <> v_reference then
    raise exception 'Provider-pending refund must remain recovery-only: %', v_claim;
  end if;
end
$pending_claim_test$;
