-- Payout recipient data includes account-holder and bank-routing metadata.
-- Drivers may inspect their own record with an active TIMOVO session; admins
-- need both an active session and aal2 for direct reads.
DROP POLICY IF EXISTS driver_reads_own_payout_recipient
  ON public.driver_payout_recipients;
DROP POLICY IF EXISTS admin_reads_payout_recipients
  ON public.driver_payout_recipients;

CREATE POLICY driver_reads_own_payout_recipient
  ON public.driver_payout_recipients
  FOR SELECT TO authenticated
  USING (
    private.timovo_session_is_active()
    AND driver_id=auth.uid()
  );

CREATE POLICY admin_reads_payout_recipients
  ON public.driver_payout_recipients
  FOR SELECT TO authenticated
  USING (
    private.timovo_session_is_active()
    AND EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=auth.uid())
    AND coalesce(auth.jwt()->>'aal','aal1')='aal2'
  );
