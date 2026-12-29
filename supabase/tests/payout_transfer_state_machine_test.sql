-- Payout transfer state machine regression: delayed events cannot reopen terminal states.
\set ON_ERROR_STOP on
BEGIN;
DO $roles$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon NOLOGIN; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='service_role') THEN CREATE ROLE service_role NOLOGIN; END IF;
END
$roles$;
CREATE SCHEMA IF NOT EXISTS private;
CREATE TABLE public.driver_payout_transfers(
 id uuid PRIMARY KEY,
 status text NOT NULL
);
\ir ../migrations/20261229120000_guard_payout_transfer_status_transitions.sql

INSERT INTO public.driver_payout_transfers(id,status) VALUES
 ('10000000-0000-4000-8000-000000000001','prepared'),
 ('10000000-0000-4000-8000-000000000002','initiating'),
 ('10000000-0000-4000-8000-000000000003','success'),
 ('10000000-0000-4000-8000-000000000004','failed'),
 ('10000000-0000-4000-8000-000000000005','reversed'),
 ('10000000-0000-4000-8000-000000000006','initiating');

-- Valid progression: preparation claim, provider pending/OTP, success, reversal.
UPDATE public.driver_payout_transfers SET status='initiating'
 WHERE id='10000000-0000-4000-8000-000000000001';
UPDATE public.driver_payout_transfers SET status='pending'
 WHERE id='10000000-0000-4000-8000-000000000001';
UPDATE public.driver_payout_transfers SET status='otp'
 WHERE id='10000000-0000-4000-8000-000000000001';
UPDATE public.driver_payout_transfers SET status='success'
 WHERE id='10000000-0000-4000-8000-000000000001';
UPDATE public.driver_payout_transfers SET status='reversed'
 WHERE id='10000000-0000-4000-8000-000000000001';

DO $assert$
DECLARE v_status text;
BEGIN
 SELECT status INTO v_status FROM public.driver_payout_transfers
  WHERE id='10000000-0000-4000-8000-000000000001';
 IF v_status<>'reversed' THEN RAISE EXCEPTION 'Valid success-to-reversed progression failed'; END IF;
 IF NOT private.timovo_payout_transfer_status_transition_allowed('pending','otp')
    OR NOT private.timovo_payout_transfer_status_transition_allowed('otp','pending')
    OR NOT private.timovo_payout_transfer_status_transition_allowed('success','reversed')
    OR NOT private.timovo_payout_transfer_status_transition_allowed('failed','failed')
    OR NOT private.timovo_payout_transfer_status_transition_allowed('initiating','rejected') THEN
   RAISE EXCEPTION 'Expected valid transfer transition was rejected';
 END IF;
 IF private.timovo_payout_transfer_status_transition_allowed('failed','pending')
    OR private.timovo_payout_transfer_status_transition_allowed('failed','success')
    OR private.timovo_payout_transfer_status_transition_allowed('reversed','pending')
    OR private.timovo_payout_transfer_status_transition_allowed('success','pending')
    OR private.timovo_payout_transfer_status_transition_allowed('prepared','success')
    OR private.timovo_payout_transfer_status_transition_allowed('rejected','pending') THEN
   RAISE EXCEPTION 'Invalid or terminal transfer transition was accepted';
 END IF;
END
$assert$;

-- Trigger must reject a delayed pending event after a failed transfer.
DO $failed_terminal$
BEGIN
 BEGIN
  UPDATE public.driver_payout_transfers SET status='pending'
   WHERE id='10000000-0000-4000-8000-000000000004';
  RAISE EXCEPTION 'Failed transfer was reopened by a delayed pending event';
 EXCEPTION WHEN check_violation THEN
  NULL;
 END;
END
$failed_terminal$;

-- Trigger must reject any event that reopens a reversed transfer.
DO $reversed_terminal$
BEGIN
 BEGIN
  UPDATE public.driver_payout_transfers SET status='pending'
   WHERE id='10000000-0000-4000-8000-000000000005';
  RAISE EXCEPTION 'Reversed transfer was reopened by a delayed pending event';
 EXCEPTION WHEN check_violation THEN
  NULL;
 END;
END
$reversed_terminal$;

-- A provider rejection is terminal and cannot be reopened.
UPDATE public.driver_payout_transfers SET status='rejected'
 WHERE id='10000000-0000-4000-8000-000000000006';
DO $rejected_terminal$
BEGIN
 BEGIN
  UPDATE public.driver_payout_transfers SET status='pending'
   WHERE id='10000000-0000-4000-8000-000000000006';
  RAISE EXCEPTION 'Rejected transfer was reopened by a delayed pending event';
 EXCEPTION WHEN check_violation THEN NULL;
 END;
END
$rejected_terminal$;

-- Duplicate same-state delivery is safe and idempotent.
UPDATE public.driver_payout_transfers SET status='failed'
 WHERE id='10000000-0000-4000-8000-000000000004';
ROLLBACK;
