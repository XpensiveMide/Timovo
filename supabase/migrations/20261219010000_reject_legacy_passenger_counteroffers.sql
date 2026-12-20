-- Keep the legacy passenger RPC callable only so old clients receive a clear
-- unsupported response instead of a misleading success-shaped result.
-- The driver-set fare policy remains: passengers accept or decline the quote.

CREATE OR REPLACE FUNCTION public.customer_counter_driver_offer(
  p_offer_id uuid,
  p_counter_fare numeric
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  RAISE EXCEPTION USING
    ERRCODE = '0A000',
    MESSAGE = 'Passenger counteroffers are not supported. Accept or decline the driver''s quoted fare.';
END;
$function$;

REVOKE ALL ON FUNCTION public.customer_counter_driver_offer(uuid,numeric)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.customer_counter_driver_offer(uuid,numeric)
  TO authenticated;

REVOKE ALL ON FUNCTION public.driver_respond_to_counteroffer(uuid,boolean)
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.driver_counter_customer_offer(uuid,numeric)
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.customer_decline_driver_counteroffer(uuid)
  FROM PUBLIC, anon, authenticated, service_role;

COMMENT ON FUNCTION public.customer_counter_driver_offer(uuid,numeric) IS
  'Deprecated compatibility endpoint. Always rejects passenger counteroffers with SQLSTATE 0A000; passengers may accept or decline the driver quote.';
