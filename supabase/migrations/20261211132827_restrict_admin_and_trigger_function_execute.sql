
-- Admin review endpoints must never be callable by unauthenticated visitors.
REVOKE EXECUTE ON FUNCTION public.admin_review_vehicle(uuid,text,text) FROM anon;
REVOKE EXECUTE ON FUNCTION public.admin_review_vehicle_document(uuid,text,text) FROM anon;

-- These are trigger-only guards. Existing triggers continue to invoke them;
-- clients must not be able to invoke them as public RPC functions.
REVOKE EXECUTE ON FUNCTION public.guard_booking_verified_documents() FROM PUBLIC, anon, authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.guard_driver_document_expiry() FROM PUBLIC, anon, authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.guard_vehicle_document_review_fields() FROM PUBLIC, anon, authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.guard_vehicle_review_fields() FROM PUBLIC, anon, authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.validate_driver_offer_vehicle() FROM PUBLIC, anon, authenticated, service_role;
