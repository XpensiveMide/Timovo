-- The notification helper is trigger-only. Clients must not invoke it as an RPC.
-- Trigger execution does not require callers to hold EXECUTE on the trigger function.
REVOKE ALL ON FUNCTION public.notify_trip_message() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.notify_trip_message() TO postgres;
