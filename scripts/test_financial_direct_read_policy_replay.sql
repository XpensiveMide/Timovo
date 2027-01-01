\set ON_ERROR_STOP on
BEGIN;

-- Apply the held financial direct-read policy migration only inside this
-- rollback-only transaction on the disposable schema-replay database.
\ir ../supabase/migrations/20261231004000_require_active_sessions_for_financial_direct_reads.sql

DO $test$
DECLARE
  v_policy record;
  v_expected integer := 9;
  v_count integer;
  v_refund_restrictive record;
BEGIN
  IF to_regclass('public.driver_payout_ledger') IS NULL
     OR to_regclass('public.driver_payout_transfers') IS NULL
     OR to_regclass('public.driver_payout_recipients') IS NULL
     OR to_regclass('public.driver_payment_disputes') IS NULL
     OR to_regclass('public.driver_cancellation_compensations') IS NULL
     OR to_regclass('public.trip_refund_requests') IS NULL THEN
    RAISE EXCEPTION 'Financial direct-read replay requires the full production schema baseline';
  END IF;

  SELECT count(*) INTO v_count
  FROM pg_policies
  WHERE schemaname='public'
    AND (
      (tablename='driver_payout_ledger' AND policyname IN ('driver_reads_own_payout_ledger','admin_reads_payout_ledger'))
      OR (tablename='driver_payout_transfers' AND policyname IN ('driver_reads_own_payout_transfers','admin_reads_payout_transfers'))
      OR (tablename='driver_payout_recipients' AND policyname IN ('driver_reads_own_payout_recipient','admin_reads_payout_recipients'))
      OR (tablename='driver_payment_disputes' AND policyname='driver_read_own_payment_disputes')
      OR (tablename='driver_cancellation_compensations' AND policyname='driver_reads_own_cancellation_compensation')
      OR (tablename='trip_refund_requests' AND policyname='trip_refund_requests_select_own_or_admin')
    );
  IF v_count <> v_expected THEN
    RAISE EXCEPTION 'Expected % guarded financial read policies after migration, found %',v_expected,v_count;
  END IF;

  FOR v_policy IN
    SELECT schemaname,tablename,policyname,qual
    FROM pg_policies
    WHERE schemaname='public'
      AND (
        (tablename='driver_payout_ledger' AND policyname IN ('driver_reads_own_payout_ledger','admin_reads_payout_ledger'))
        OR (tablename='driver_payout_transfers' AND policyname IN ('driver_reads_own_payout_transfers','admin_reads_payout_transfers'))
        OR (tablename='driver_payout_recipients' AND policyname IN ('driver_reads_own_payout_recipient','admin_reads_payout_recipients'))
        OR (tablename='driver_payment_disputes' AND policyname='driver_read_own_payment_disputes')
        OR (tablename='driver_cancellation_compensations' AND policyname='driver_reads_own_cancellation_compensation')
        OR (tablename='trip_refund_requests' AND policyname='trip_refund_requests_select_own_or_admin')
      )
  LOOP
    IF coalesce(v_policy.qual,'') NOT ILIKE '%timovo_session_is_active%' THEN
      RAISE EXCEPTION 'Policy %.% does not enforce active TIMOVO session',v_policy.tablename,v_policy.policyname;
    END IF;
  END LOOP;

  FOR v_policy IN
    SELECT tablename,policyname,qual
    FROM pg_policies
    WHERE schemaname='public'
      AND policyname IN ('admin_reads_payout_ledger','admin_reads_payout_transfers','admin_reads_payout_recipients')
  LOOP
    IF coalesce(v_policy.qual,'') NOT ILIKE '%aal2%' THEN
      RAISE EXCEPTION 'Admin policy %.% does not require AAL2',v_policy.tablename,v_policy.policyname;
    END IF;
    IF coalesce(v_policy.qual,'') NOT ILIKE '%admin_users%' THEN
      RAISE EXCEPTION 'Admin policy %.% does not check admin membership',v_policy.tablename,v_policy.policyname;
    END IF;
  END LOOP;

  SELECT * INTO v_refund_restrictive
  FROM pg_policies
  WHERE schemaname='public'
    AND tablename='trip_refund_requests'
    AND policyname='timovo_require_active_auth_session'
    AND permissive='RESTRICTIVE'
    AND cmd='ALL';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Existing restrictive refund session policy must remain intact';
  END IF;
  IF coalesce(v_refund_restrictive.qual,'') NOT ILIKE '%timovo_session_is_active%'
     OR coalesce(v_refund_restrictive.with_check,'') NOT ILIKE '%timovo_session_is_active%' THEN
    RAISE EXCEPTION 'Existing restrictive refund session policy must remain intact';
  END IF;
END
$test$;

-- The migration is tested against the full disposable baseline, then all DDL
-- is rolled back. This does not change the replay baseline or production.
ROLLBACK;
