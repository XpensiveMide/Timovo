# Schema replay secret setup

The repository Actions secret `TIMOVO_SCHEMA_SOURCE_DB_URL` is configured by the repository owner. The feature-branch replay workflow uses it only to export the live public and private application schemas plus Storage configuration, then restores and tests migrations against a disposable local Supabase database. It does not apply migrations to the live project.

The public and private application schema export uses PostgreSQL schema-only mode. It contains database definitions only, not application table rows. The Storage baseline captures bucket settings and policy definitions only; it does not copy Storage object rows or file contents.
