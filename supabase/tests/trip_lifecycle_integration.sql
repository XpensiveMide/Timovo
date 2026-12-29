\set ON_ERROR_STOP on
BEGIN;

INSERT INTO public.drivers(id,verification_status,licence_current)
VALUES ('11111111-1111-4111-8111-111111111111','approved',true);
INSERT INTO public.vehicles(id,driver_id,verification_status,documents_current)
VALUES ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','approved',true);
INSERT INTO public.bookings(id,customer_id,driver_id,vehicle_id,status)
VALUES
 ('20000000-0000-4000-8000-000000000001','99999999-9999-4999-8999-999999999999','11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','accepted'),
 ('20000000-0000-4000-8000-000000000002','99999999-9999-4999-8999-999999999999','11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','accepted'),
 ('20000000-0000-4000-8000-000000000003','99999999-9999-4999-8999-999999999999',null,null,'pending');
INSERT INTO public.admin_users(user_id) VALUES ('33333333-3333-4333-8333-333333333333');

-- Capture the random PIN through the privileged test session, never through
-- a direct client grant. The production RPC remains the only client read path.
SELECT set_config('test.timovo_pickup_code',
  (SELECT pickup_code FROM private.timovo_booking_pickup_codes
   WHERE booking_id='20000000-0000-4000-8000-000000000001'), true);
SELECT set_config('test.timovo_pickup_code_2',
  (SELECT pickup_code FROM private.timovo_booking_pickup_codes
   WHERE booking_id='20000000-0000-4000-8000-000000000002'), true);

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','99999999-9999-4999-8999-999999999999',true);

DO $passenger$
DECLARE v jsonb;
BEGIN
  v := public.customer_get_pickup_code('20000000-0000-4000-8000-000000000001');
  IF v->>'pickup_code' IS DISTINCT FROM current_setting('test.timovo_pickup_code') THEN
    RAISE EXCEPTION 'Assigned passenger did not receive the correct pickup code';
  END IF;
  BEGIN
    PERFORM public.customer_get_pickup_code('20000000-0000-4000-8000-000000000002');
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'Passenger could not retrieve their own second booking code: %', SQLERRM;
  END;
END
$passenger$;

-- A pending request must not receive or reveal a pickup PIN before driver acceptance.
RESET ROLE;
DO $pending_booking_private_check$
BEGIN
  IF EXISTS (SELECT 1 FROM private.timovo_booking_pickup_codes
    WHERE booking_id='20000000-0000-4000-8000-000000000003') THEN
    RAISE EXCEPTION 'A pending booking received a pickup code before driver acceptance';
  END IF;
END
$pending_booking_private_check$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','99999999-9999-4999-8999-999999999999',true);
DO $pending_booking_rpc_check$
BEGIN
  BEGIN
    PERFORM public.customer_get_pickup_code('20000000-0000-4000-8000-000000000003');
    RAISE EXCEPTION 'Passenger retrieved a pickup code before driver acceptance';
  EXCEPTION WHEN SQLSTATE 'P0002' THEN
    NULL;
  END;
END
$pending_booking_rpc_check$;

-- A different passenger must not retrieve the first passenger's code.
SELECT set_config('request.jwt.claim.sub','88888888-8888-4888-8888-888888888888',true);
DO $isolation$
BEGIN
  BEGIN
    PERFORM public.customer_get_pickup_code('20000000-0000-4000-8000-000000000001');
    RAISE EXCEPTION 'A different passenger unexpectedly read the pickup code';
  EXCEPTION WHEN SQLSTATE 'P0002' THEN
    NULL;
  END;
END
$isolation$;

-- The assigned driver alone can mark arrival; a different driver is rejected.
SELECT set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',true);
DO $wrong_driver$
BEGIN
  BEGIN
    PERFORM public.driver_update_trip_status(
      '20000000-0000-4000-8000-000000000001','arrived',NULL);
    RAISE EXCEPTION 'An unassigned driver unexpectedly updated the trip';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='An unassigned driver unexpectedly updated the trip' THEN RAISE; END IF;
    IF SQLERRM NOT LIKE 'This trip is not assigned%' THEN RAISE; END IF;
  END;
END
$wrong_driver$;

-- Administrator identities must never operate driver trip controls.
SELECT set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
DO $admin_guard$
BEGIN
  BEGIN
    PERFORM public.driver_update_trip_status(
      '20000000-0000-4000-8000-000000000001','arrived',NULL);
    RAISE EXCEPTION 'Administrator unexpectedly updated a driver trip';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='Administrator unexpectedly updated a driver trip' THEN RAISE; END IF;
    IF SQLERRM <> 'Administrator accounts cannot update driver trip status' THEN RAISE; END IF;
  END;
END
$admin_guard$;

SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
SELECT public.driver_update_trip_status(
  '20000000-0000-4000-8000-000000000001','arrived',NULL);

-- Exercise the second assigned booking against live eligibility rechecks.
SELECT public.driver_update_trip_status(
  '20000000-0000-4000-8000-000000000002','arrived',NULL);

RESET ROLE;
UPDATE public.drivers SET licence_current=false
WHERE id='11111111-1111-4111-8111-111111111111';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
DO $licence_guard$
BEGIN
  BEGIN
    PERFORM public.driver_update_trip_status(
      '20000000-0000-4000-8000-000000000002','in_progress',
      current_setting('test.timovo_pickup_code_2'));
    RAISE EXCEPTION 'Trip started with an expired driver licence';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='Trip started with an expired driver licence' THEN RAISE; END IF;
    IF SQLERRM NOT LIKE 'Your driver approval or licence is no longer current%' THEN RAISE; END IF;
  END;
END
$licence_guard$;

RESET ROLE;
UPDATE public.drivers SET licence_current=true
WHERE id='11111111-1111-4111-8111-111111111111';
UPDATE public.vehicles SET documents_current=false
WHERE id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
DO $vehicle_guard$
BEGIN
  BEGIN
    PERFORM public.driver_update_trip_status(
      '20000000-0000-4000-8000-000000000002','in_progress',
      current_setting('test.timovo_pickup_code_2'));
    RAISE EXCEPTION 'Trip started with expired vehicle documents';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='Trip started with expired vehicle documents' THEN RAISE; END IF;
    IF SQLERRM NOT LIKE 'The vehicle assigned to this trip is no longer approved%' THEN RAISE; END IF;
  END;
END
$vehicle_guard$;

RESET ROLE;
UPDATE public.vehicles SET documents_current=true
WHERE id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

-- A vehicle that loses approval after passenger acceptance cannot start.
UPDATE public.vehicles SET verification_status='pending'
WHERE id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
DO $vehicle_approval_guard$
BEGIN
  BEGIN
    PERFORM public.driver_update_trip_status(
      '20000000-0000-4000-8000-000000000002','in_progress',
      current_setting('test.timovo_pickup_code_2'));
    RAISE EXCEPTION 'Trip started after vehicle approval was revoked';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='Trip started after vehicle approval was revoked' THEN RAISE; END IF;
    IF SQLERRM NOT LIKE 'The vehicle assigned to this trip is no longer approved%' THEN RAISE; END IF;
  END;
END
$vehicle_approval_guard$;
RESET ROLE;
UPDATE public.vehicles SET verification_status='approved'
WHERE id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

-- A driver whose approval is revoked after acceptance cannot start.
UPDATE public.drivers SET verification_status='pending'
WHERE id='11111111-1111-4111-8111-111111111111';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
DO $driver_approval_guard$
BEGIN
  BEGIN
    PERFORM public.driver_update_trip_status(
      '20000000-0000-4000-8000-000000000002','in_progress',
      current_setting('test.timovo_pickup_code_2'));
    RAISE EXCEPTION 'Trip started after driver approval was revoked';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='Trip started after driver approval was revoked' THEN RAISE; END IF;
    IF SQLERRM NOT LIKE 'Your driver approval or licence is no longer current%' THEN RAISE; END IF;
  END;
END
$driver_approval_guard$;
RESET ROLE;
UPDATE public.drivers SET verification_status='approved'
WHERE id='11111111-1111-4111-8111-111111111111';

-- A vehicle reassigned to another driver cannot be used for this accepted trip.
INSERT INTO public.drivers(id,verification_status,licence_current)
VALUES ('22222222-2222-4222-8222-222222222222','approved',true);
UPDATE public.vehicles SET driver_id='22222222-2222-4222-8222-222222222222'
WHERE id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
DO $vehicle_owner_guard$
BEGIN
  BEGIN
    PERFORM public.driver_update_trip_status(
      '20000000-0000-4000-8000-000000000002','in_progress',
      current_setting('test.timovo_pickup_code_2'));
    RAISE EXCEPTION 'Trip started with a vehicle no longer owned by the assigned driver';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='Trip started with a vehicle no longer owned by the assigned driver' THEN RAISE; END IF;
    IF SQLERRM NOT LIKE 'The vehicle assigned to this trip is no longer approved%' THEN RAISE; END IF;
  END;
END
$vehicle_owner_guard$;
RESET ROLE;
UPDATE public.vehicles SET driver_id='11111111-1111-4111-8111-111111111111'
WHERE id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

UPDATE public.bookings SET status='cancelled'
WHERE id='20000000-0000-4000-8000-000000000002';

-- State skips are rejected before a trip can start.
DO $state_guard$
BEGIN
  BEGIN
    PERFORM public.driver_update_trip_status(
      '20000000-0000-4000-8000-000000000001','completed',NULL);
    RAISE EXCEPTION 'Trip skipped directly from arrived to completed';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='Trip skipped directly from arrived to completed' THEN RAISE; END IF;
    IF SQLERRM NOT LIKE 'Only an active trip can be completed%' THEN RAISE; END IF;
  END;
END
$state_guard$;

-- Five wrong codes lock the pickup attempt; even the right code is blocked
-- until the lock expires.
DO $lockout$
DECLARE i integer; v jsonb; v_wrong_code text;
BEGIN
  v_wrong_code := case when current_setting('test.timovo_pickup_code')='000000' then '000001' else '000000' end;
  FOR i IN 1..5 LOOP
    v := public.driver_update_trip_status(
      '20000000-0000-4000-8000-000000000001','in_progress',v_wrong_code);
    IF v->>'ok' IS DISTINCT FROM 'false' THEN
      RAISE EXCEPTION 'Incorrect pickup code attempt % was not rejected', i;
    END IF;
  END LOOP;
  v := public.driver_update_trip_status(
    '20000000-0000-4000-8000-000000000001','in_progress',
    current_setting('test.timovo_pickup_code'));
  IF v->>'ok' IS DISTINCT FROM 'false'
    OR v->>'message' NOT LIKE 'Pickup code attempts are temporarily locked%' THEN
    RAISE EXCEPTION 'Correct PIN was not blocked during the five-attempt lockout';
  END IF;
END
$lockout$;

RESET ROLE;
-- Move the lock into the past to test the expiry path deterministically.
UPDATE private.timovo_booking_pickup_codes
SET locked_until=pg_catalog.now()-interval '1 second'
WHERE booking_id='20000000-0000-4000-8000-000000000001';

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
DO $start$
DECLARE v jsonb;
BEGIN
  v := public.driver_update_trip_status(
    '20000000-0000-4000-8000-000000000001','in_progress',
    current_setting('test.timovo_pickup_code'));
  IF v->>'ok' IS DISTINCT FROM 'true' THEN
    RAISE EXCEPTION 'Correct pickup code did not start the trip: %',v;
  END IF;
  IF (SELECT status FROM public.bookings
      WHERE id='20000000-0000-4000-8000-000000000001') <> 'in_progress' THEN
    RAISE EXCEPTION 'Trip did not transition to in_progress';
  END IF;
END
$start$;

SELECT public.driver_update_trip_status(
  '20000000-0000-4000-8000-000000000001','completed',NULL);

RESET ROLE;
DO $cleanup$
BEGIN
  IF EXISTS (SELECT 1 FROM private.timovo_booking_pickup_codes
    WHERE booking_id='20000000-0000-4000-8000-000000000001') THEN
    RAISE EXCEPTION 'Pickup code was not deleted after completion';
  END IF;
  IF EXISTS (SELECT 1 FROM private.timovo_booking_pickup_codes
    WHERE booking_id='20000000-0000-4000-8000-000000000002') THEN
    RAISE EXCEPTION 'Pickup code was not deleted after cancellation';
  END IF;
END
$cleanup$;

ROLLBACK;
