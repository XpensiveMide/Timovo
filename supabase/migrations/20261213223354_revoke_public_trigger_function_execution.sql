-- Trigger-only functions must not be callable through the public Data API.
-- Existing triggers continue to execute these functions; this only removes direct EXECUTE grants.
REVOKE EXECUTE ON FUNCTION public.protect_driver_status() FROM PUBLIC, anon, authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.protect_profile_role() FROM PUBLIC, anon, authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.validate_new_booking() FROM PUBLIC, anon, authenticated, service_role;
