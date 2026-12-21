# Schema replay secret setup

The repository Actions secret `TIMOVO_SCHEMA_SOURCE_DB_URL` is configured by the repository owner. The feature-branch replay workflow uses it read-only to export the live `public` and `private` database schemas with ACL grants preserved, plus Storage bucket settings and Storage policy definitions.

The exports use schema-only mode: no table rows, Auth users, bookings, messages, financial records, verification documents, Storage objects, or uploaded files are copied. The workflow restores these definitions into a disposable local Supabase stack, then replays and tests feature migrations there. It does not apply migrations to the live project.
