-- Restore the strict driver-set fare security boundary after the dual-workspace
-- migration accidentally re-granted authenticated EXECUTE on legacy negotiation RPCs.
-- Drivers submit one final fare; passengers may accept or decline only.

BEGIN;

REVOKE ALL ON FUNCTION public.customer_counter_driver_offer(uuid, numeric)
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.driver_counter_customer_offer(uuid, numeric)
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.driver_respond_to_counteroffer(uuid, boolean)
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.customer_decline_driver_counteroffer(uuid)
  FROM PUBLIC, anon, authenticated, service_role;

COMMIT;
