-- REVIEW-ONLY PROPOSAL. DO NOT RUN AGAINST PRODUCTION.
-- This script is intentionally stored outside supabase/migrations/.
-- It is not an approved or applied migration.
--
-- Verified frontend operations:
-- driver_locations: SELECT, INSERT/UPSERT, UPDATE, DELETE
-- driver_verification_documents: SELECT, INSERT, UPDATE (admin review)
-- notifications: SELECT, UPDATE (read_at)
-- trip_messages: SELECT, INSERT
-- trip_reviews: SELECT; writes use guarded RPC
-- trip_safety_reports: SELECT; writes/reviews use guarded RPC
--
-- Narrow only authenticated's direct table privileges. Preserve service_role,
-- table owners, RLS policies, functions, Storage, sequences and default ACLs.

begin;

revoke all privileges on table public.driver_locations from authenticated;
grant select, insert, update, delete on table public.driver_locations to authenticated;

revoke all privileges on table public.driver_verification_documents from authenticated;
grant select, insert, update on table public.driver_verification_documents to authenticated;

revoke all privileges on table public.notifications from authenticated;
grant select, update on table public.notifications to authenticated;

revoke all privileges on table public.trip_messages from authenticated;
grant select, insert on table public.trip_messages to authenticated;

revoke all privileges on table public.trip_reviews from authenticated;
grant select on table public.trip_reviews to authenticated;

revoke all privileges on table public.trip_safety_reports from authenticated;
grant select on table public.trip_safety_reports to authenticated;

commit;
