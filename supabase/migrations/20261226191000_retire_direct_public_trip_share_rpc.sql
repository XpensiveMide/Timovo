-- Apply only after the public-trip-share Edge Function and updated trip-share page
-- are deployed and verified. This retires direct REST RPC access without breaking
-- older pages during the staged rollout.
REVOKE ALL ON FUNCTION public.get_public_trip_share(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_public_trip_share(text) TO service_role;
