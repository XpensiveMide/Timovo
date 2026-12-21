-- Disposable regression test for the production one-open-checkout invariant.
-- The surrounding workflow runs this against a fresh fixture database.
begin;

do $$
declare
  test_booking_id uuid := gen_random_uuid();
  test_payer_id uuid := gen_random_uuid();
  open_count integer;
begin
  insert into public.trip_payment_attempts (
    booking_id, payer_id, provider, provider_reference, idempotency_key,
    amount, currency, status
  ) values (
    test_booking_id, test_payer_id, 'paystack', 'TIMOVO_TEST_FIRST',
    'checkout-test-first', 1500, 'NGN', 'pending'
  );

  begin
    insert into public.trip_payment_attempts (
      booking_id, payer_id, provider, provider_reference, idempotency_key,
      amount, currency, status
    ) values (
      test_booking_id, test_payer_id, 'paystack', 'TIMOVO_TEST_SECOND',
      'checkout-test-second', 1500, 'NGN', 'pending'
    );
    raise exception 'A second open Paystack attempt was incorrectly accepted';
  exception
    when unique_violation then
      null;
  end;

  select count(*) into open_count
  from public.trip_payment_attempts
  where booking_id = test_booking_id
    and provider = 'paystack'
    and status in ('created', 'pending');

  if open_count <> 1 then
    raise exception 'Expected exactly one open attempt, found %', open_count;
  end if;

  update public.trip_payment_attempts
  set status = 'failed'
  where booking_id = test_booking_id
    and provider = 'paystack'
    and status = 'pending';

  insert into public.trip_payment_attempts (
    booking_id, payer_id, provider, provider_reference, idempotency_key,
    amount, currency, status
  ) values (
    test_booking_id, test_payer_id, 'paystack', 'TIMOVO_TEST_RETRY',
    'checkout-test-retry', 1500, 'NGN', 'pending'
  );

  select count(*) into open_count
  from public.trip_payment_attempts
  where booking_id = test_booking_id
    and provider = 'paystack'
    and status in ('created', 'pending');

  if open_count <> 1 then
    raise exception 'A legitimate retry after a failed attempt was not allowed';
  end if;
end;
$$;

rollback;
