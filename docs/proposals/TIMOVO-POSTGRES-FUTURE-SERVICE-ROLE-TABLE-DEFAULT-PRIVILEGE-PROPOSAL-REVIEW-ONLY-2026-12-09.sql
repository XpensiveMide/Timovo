-- REVIEW-ONLY PROPOSAL. DO NOT RUN AGAINST PRODUCTION.
-- Affects only future tables created by postgres in public.
-- Existing table grants and RLS policies are not changed.
-- Apply only after a complete server-side caller inventory and isolated test.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM service_role;
