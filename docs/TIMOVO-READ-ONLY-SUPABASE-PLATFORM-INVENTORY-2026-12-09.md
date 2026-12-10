# TIMOVO Read-Only Platform Inventory — 2026-12-09

## Scope
A read-only inspection of the live Supabase project was performed to improve recovery evidence. No user-row contents were queried or copied into this report.

## Findings
- Project status: `ACTIVE_HEALTHY`; PostgreSQL 17.
- Supabase returned verbose table/column/foreign-key metadata across the non-system schemas. This provides a current schema inventory reference, not a database dump.
- Extension inventory was retrieved. The inventory includes installed Supabase-relevant extensions such as `pgcrypto`, `pg_graphql`, `pgsodium`, `postgis`, `pg_cron`, `pg_net`, `vector`, and `supabase_vault`. The full tool output distinguishes installed extensions from available-but-not-installed extensions; do not treat every listed extension as enabled.
- Two active Edge Functions were listed:
  - `paystack-webhook`, version 2, JWT verification disabled.
  - `trip-payment-checkout`, version 3, JWT verification enabled.
  Their source was not changed or redeployed during this inventory.
- Storage bucket metadata returned two buckets:
  - `driver-documents`: private.
  - `profile-photos`: public, with a 5 MiB file-size limit and JPEG/PNG/WebP MIME restrictions.
- This query retrieved bucket configuration metadata only. It did not enumerate or download stored objects or their binary contents.

## Recovery significance
The live schema metadata, extension inventory, function inventory and bucket configuration help describe the current project and can support a future reconstruction/restore plan. They do not replace:
- a complete PostgreSQL schema-and-data dump,
- a separate Auth backup,
- a separate Storage object archive,
- secret/configuration recovery,
- an isolated restore and validation.

## Safety boundary
All operations in this inventory were read-only. No SQL DDL/DML was applied; no users, bookings, payments, Storage objects, secrets, functions, deployments or infrastructure were changed. No backup archive was created and no restore was attempted.
