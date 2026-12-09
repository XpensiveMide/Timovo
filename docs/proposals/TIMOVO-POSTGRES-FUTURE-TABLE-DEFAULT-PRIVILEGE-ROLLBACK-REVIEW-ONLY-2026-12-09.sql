-- REVIEW-ONLY ROLLBACK. DO NOT RUN AGAINST PRODUCTION.
-- Restores the observed pre-proposal postgres-created table defaults:
-- ALL table privileges to anon and authenticated in schema public.
-- This affects only future tables created by postgres, not existing tables.

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  GRANT ALL ON TABLES TO anon, authenticated;
