-- Enforce active-session and administrator AAL2 requirements as restrictive
-- SELECT policies. Restrictive policies are ANDed with every permissive policy,
-- so a later broad permissive policy cannot bypass these boundaries.
DO $migration$
DECLARE
  v_table text;
BEGIN
  FOREACH v_table IN ARRAY ARRAY[
    'driver_payout_ledger',
    'driver_payout_transfers',
    'driver_payout_recipients',
    'driver_payment_disputes',
    'driver_cancellation_compensations',
    'trip_refund_requests'
  ]
  LOOP
    IF to_regclass(format('public.%I',v_table)) IS NOT NULL THEN
      EXECUTE format('DROP POLICY IF EXISTS timovo_financial_read_restriction ON public.%I',v_table);
      EXECUTE format(
        'CREATE POLICY timovo_financial_read_restriction ON public.%I AS RESTRICTIVE FOR SELECT TO authenticated USING (
          private.timovo_session_is_active()
          AND (
            NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid()))
            OR COALESCE((SELECT auth.jwt())->>''aal'',''aal1'')=''aal2''
          )
        )',v_table
      );
    END IF;
  END LOOP;
END
$migration$;
