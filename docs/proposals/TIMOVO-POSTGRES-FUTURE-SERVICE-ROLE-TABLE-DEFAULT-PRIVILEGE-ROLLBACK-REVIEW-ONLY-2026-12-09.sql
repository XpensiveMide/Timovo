-- REVIEW-ONLY ROLLBACK. DO NOT RUN AGAINST PRODUCTION.
-- Restores the observed broad default table privileges for service_role
-- on future tables created by postgres in public. Existing tables unchanged.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  GRANT ALL ON TABLES TO service_role;
