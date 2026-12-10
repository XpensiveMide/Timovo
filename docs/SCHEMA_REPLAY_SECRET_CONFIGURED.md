# Schema replay secret setup

The repository Actions secret `TIMOVO_SCHEMA_SOURCE_DB_URL` is configured by the repository owner. The feature-branch replay workflow uses it only to export the live public schema and Storage configuration, then restores and tests migrations against a disposable local Supabase database. It does not apply migrations to the live project.
