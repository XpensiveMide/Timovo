# Migration Ownership and Default-Privilege Remediation Findings — 2026-12-07

## Scope and safety
Read-only inspection of the live TIMOVO Supabase project and the GitHub feature branch. No database permissions, schema, application code, or production deployment were changed.

Project: `xgtqeoeuxlvqwyqyolki`
Repository: `XpensiveMide/Timovo`
Branch inspected: `feature/timovo-live-trip-map`

## Live ownership findings

Catalog query grouped public relations by kind and owner:
- 15 public ordinary tables (`relkind = r`) are owned by `postgres`.
- No other public relation kinds were returned by that inventory query.

Catalog query grouped public routines by owner and kind:
- 36 public functions (`prokind = f`) are owned by `postgres`.

The prior default-ACL audit found that `postgres` has defaults in schema `public` granting:
- all table privileges to `anon` and `authenticated` for newly created tables;
- EXECUTE to `anon` and `authenticated` for newly created functions;
- USAGE, SELECT, and UPDATE on newly created sequences to `anon` and `authenticated`.

Because the inspected application tables and functions are owned by `postgres`, the `postgres` default ACL is operationally relevant to future objects created by that owner. Default privileges are creator-specific and affect future objects only; changing them does not repair existing object ACLs.

## Repository and migration-history finding

The feature-branch repository root contains a `supabase/` directory. Its inspected contents contain `drafts/` only; no `supabase/migrations/` directory was present. The live `supabase_migrations.schema_migrations` table returned 39 migration records, with the latest recorded migration:
- version `20261207121935`
- name `add_fare_snapshot_and_secure_payment_attempt_foundation`

This establishes a repository-to-live-history traceability gap in the inspected branch. It does not establish that the live database is missing migrations, nor does it establish where the original migration files are stored. Do not reconstruct or replay historical migrations from memory or database state.

## Safe remediation requirements

Before changing default privileges:
1. Recover the authoritative migration source/history and establish how migrations are applied to this project.
2. Verify the actual role used to create future migration objects. Current ownership evidence points to `postgres` for inspected public tables/functions, but does not prove every future deployment path uses that role.
3. Export and independently preserve database schema/data, Auth recovery material, Storage object bytes, and relevant configuration/secrets; then complete a restore rehearsal. The existing backup audit says this is not yet complete.
4. Inventory every existing table/function/sequence grant and map intended client access before changing any ACL.
5. Prepare a narrowly scoped, creator-specific default-privilege migration. Preserve intentional application access explicitly. Do not blanket revoke existing grants or change existing object ACLs as a side effect.
6. Test in a disposable restored environment: create representative table/function/sequence objects as the verified migration owner; confirm `anon` and `authenticated` receive no unintended default privileges; apply explicit least-privilege grants and RLS; verify legitimate signup, booking, dispatch, chat, location, notifications, and admin workflows.
7. Run Supabase security advisors and regression tests, review the exact migration, then schedule a controlled deployment with rollback/recovery evidence.

## Decision

**No production ACL change and no migration file were created.** The authoritative migration source and safe restore environment are not yet established. The next safe action is to recover/verify migration provenance and backup/restore capability, then draft and test the remediation away from production.

This document records findings only; it is not an executable migration or an authorization to change production permissions.


## Additional provenance checks

A second inspection of the `main` branch root found no `supabase/` directory at all. The feature branch has `supabase/drafts/`, but no migration history directory. This confirms that neither inspected branch currently contains the authoritative 39-file migration sequence.

The live SQL connection reports both `current_user` and `session_user` as `postgres`. The `supabase_migrations.schema_migrations` relation is also owned by `postgres`. This confirms the role used by this read-only inspection and the owner of the history table; it still does not prove the role used by every historical or future deployment mechanism.

The live migration history contains 39 rows, from `20261206080843` through `20261207121935`. The exact ordered names were inspected during this review. They should be used as a recovery checklist when locating the authoritative source, not as a substitute for migration SQL.

## Security advisor snapshot

A fresh Supabase security-advisor read returned:
- 17 authenticated-callable `SECURITY DEFINER` functions (warning category).
- 1 warning that leaked-password protection is disabled.

The 17 functions overlap the previously reviewed application RPC surface. This advisor classification is a review signal, not proof that the functions are exploitable: each callable function still needs its authorization checks and intended caller set reviewed. Do not revoke them indiscriminately; doing so could break booking, driver, customer, safety-report, rating, or admin workflows. The leaked-password setting should be evaluated as an Auth hardening task, with the available plan/settings constraints checked before any change.

No advisor setting or database permission was changed in this inspection.
