-- Close direct-read session gaps on financial records.
-- Guard each table independently because deployments may introduce these
-- financial modules in different migration batches.
DO $migration$
BEGIN
 IF to_regclass('public.driver_payout_ledger') IS NOT NULL THEN
  EXECUTE 'DROP POLICY IF EXISTS driver_reads_own_payout_ledger ON public.driver_payout_ledger';
  EXECUTE $policy$CREATE POLICY driver_reads_own_payout_ledger ON public.driver_payout_ledger
   FOR SELECT TO authenticated USING (
    private.timovo_session_is_active() AND driver_id=(SELECT auth.uid())
   )$policy$;
  EXECUTE 'DROP POLICY IF EXISTS admin_reads_payout_ledger ON public.driver_payout_ledger';
  EXECUTE $policy$CREATE POLICY admin_reads_payout_ledger ON public.driver_payout_ledger
   FOR SELECT TO authenticated USING (
    private.timovo_session_is_active()
    AND EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid()))
    AND COALESCE((SELECT auth.jwt())->>'aal','aal1')='aal2'
   )$policy$;
 END IF;

 IF to_regclass('public.driver_payout_transfers') IS NOT NULL THEN
  EXECUTE 'DROP POLICY IF EXISTS driver_reads_own_payout_transfers ON public.driver_payout_transfers';
  EXECUTE $policy$CREATE POLICY driver_reads_own_payout_transfers ON public.driver_payout_transfers
   FOR SELECT TO authenticated USING (
    private.timovo_session_is_active() AND driver_id=(SELECT auth.uid())
   )$policy$;
  EXECUTE 'DROP POLICY IF EXISTS admin_reads_payout_transfers ON public.driver_payout_transfers';
  EXECUTE $policy$CREATE POLICY admin_reads_payout_transfers ON public.driver_payout_transfers
   FOR SELECT TO authenticated USING (
    private.timovo_session_is_active()
    AND EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid()))
    AND COALESCE((SELECT auth.jwt())->>'aal','aal1')='aal2'
   )$policy$;
 END IF;

 IF to_regclass('public.driver_payout_recipients') IS NOT NULL THEN
  EXECUTE 'DROP POLICY IF EXISTS driver_reads_own_payout_recipient ON public.driver_payout_recipients';
  EXECUTE $policy$CREATE POLICY driver_reads_own_payout_recipient ON public.driver_payout_recipients
   FOR SELECT TO authenticated USING (
    private.timovo_session_is_active() AND driver_id=(SELECT auth.uid())
   )$policy$;
  EXECUTE 'DROP POLICY IF EXISTS admin_reads_payout_recipients ON public.driver_payout_recipients';
  EXECUTE $policy$CREATE POLICY admin_reads_payout_recipients ON public.driver_payout_recipients
   FOR SELECT TO authenticated USING (
    private.timovo_session_is_active()
    AND EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid()))
    AND COALESCE((SELECT auth.jwt())->>'aal','aal1')='aal2'
   )$policy$;
 END IF;

 IF to_regclass('public.driver_payment_disputes') IS NOT NULL THEN
  EXECUTE 'DROP POLICY IF EXISTS driver_read_own_payment_disputes ON public.driver_payment_disputes';
  EXECUTE 'DROP POLICY IF EXISTS driver_reads_own_payment_disputes ON public.driver_payment_disputes';
  EXECUTE $policy$CREATE POLICY driver_read_own_payment_disputes ON public.driver_payment_disputes
   FOR SELECT TO authenticated USING (
    private.timovo_session_is_active() AND driver_id=(SELECT auth.uid())
   )$policy$;
 END IF;

 IF to_regclass('public.driver_cancellation_compensations') IS NOT NULL THEN
  EXECUTE 'DROP POLICY IF EXISTS driver_reads_own_cancellation_compensation ON public.driver_cancellation_compensations';
  EXECUTE $policy$CREATE POLICY driver_reads_own_cancellation_compensation ON public.driver_cancellation_compensations
   FOR SELECT TO authenticated USING (
    private.timovo_session_is_active() AND driver_id=(SELECT auth.uid())
   )$policy$;
 END IF;

 IF to_regclass('public.trip_refund_requests') IS NOT NULL THEN
  EXECUTE 'DROP POLICY IF EXISTS trip_refund_requests_select_own_or_admin ON public.trip_refund_requests';
  EXECUTE $policy$CREATE POLICY trip_refund_requests_select_own_or_admin ON public.trip_refund_requests
   FOR SELECT TO authenticated USING (
    private.timovo_session_is_active()
    AND (
     passenger_id=(SELECT auth.uid())
     OR (
      EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid()))
      AND COALESCE((SELECT auth.jwt())->>'aal','aal1')='aal2'
     )
    )
   )$policy$;
 END IF;
END
$migration$;
