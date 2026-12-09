-- REVIEW-ONLY ROLLBACK. DO NOT RUN AGAINST PRODUCTION.
-- Restores the verified pre-proposal direct table-level grant state:
-- authenticated held ALL table privileges on each of these six tables.
-- Does not alter default privileges, column ACLs, RLS, other roles or policies.

begin;

grant all privileges on table public.driver_locations to authenticated;
grant all privileges on table public.driver_verification_documents to authenticated;
grant all privileges on table public.notifications to authenticated;
grant all privileges on table public.trip_messages to authenticated;
grant all privileges on table public.trip_reviews to authenticated;
grant all privileges on table public.trip_safety_reports to authenticated;

commit;
