-- REVIEW-ONLY PROPOSAL. DO NOT RUN AGAINST PRODUCTION.
-- This is a proposal for the default ACL of objects CREATED BY postgres
-- in schema public. It affects future tables only; existing tables are unchanged.
-- It deliberately does not alter supabase_admin, service_role, sequences,
-- functions, schema usage, RLS, or existing table ACLs.
--
-- Intended policy: newly created public tables receive no automatic
-- table privileges for anon/authenticated. Each app migration must explicitly
-- grant only required privileges after enabling RLS and adding policies.

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM anon, authenticated;
