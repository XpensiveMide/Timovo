# TIMOVO Supabase migration reconciliation gate

**Status: BLOCKED — do not bulk-push, repair migration history, or deploy database changes until reconciled.**

Review snapshot: 18 December 2026  
Repository: `XpensiveMide/Timovo`  
Reviewed branch: `feature/role-private-ai`  
Production Supabase project: `xgtqeoeuxlvqwyqyolki`

## Read-only findings

The live `supabase_migrations.schema_migrations` ledger reports 169 applied migrations, with latest version `20261216044008`.

The reviewed branch contains 118 SQL migration files. Only 7 filenames have an exact version prefix matching an applied production ledger version. Consequently:

- 111 branch migration files do not have an exact version match in the production ledger.
- 162 production ledger versions have no exact-version file in the reviewed branch.
- 80 applied migration names are not present as exact filenames in the branch.
- 29 branch migration names are not present in the production ledger by name.
- 8 version prefixes are duplicated across branch files. A Supabase migration directory must not contain multiple files with the same version.

Duplicated branch versions observed:

- `20261214120000` — 3 files
- `20261214130000` — 3 files
- `20261214133000` — 2 files
- `20261214140000` — 3 files
- `20261214150000` — 3 files
- `20261214160000` — 3 files
- `20261214170000` — 2 files
- `20261215170000` — 2 files

These are version-ledger comparisons, not proof that the live schema is missing the corresponding SQL changes. Some live migrations may have been applied under different versions or names. The schema and function definitions must be compared before deciding whether a migration is already represented.

## Required release procedure

1. Freeze migration pushes and do not use `migration repair` as a shortcut.
2. Obtain a verified backup and restore it to an isolated database before testing.
3. Build a mapping of every applied production migration to its corresponding repository change using SQL contents, schema/function definitions, and commit history—not names alone.
4. Resolve duplicate local version prefixes. Assign unique versions only after establishing the correct chronological dependency order.
5. Determine which branch migrations are already represented in production under alternate versions and which are genuinely unapplied.
6. Replay only the genuinely missing migrations in dependency order on the isolated database.
7. Run database regression tests and compare the resulting schema/functions with the expected branch state.
8. Only after a successful restore/replay and explicit release approval should a production migration plan be considered.

## Safety boundary

This review used read-only GitHub and Supabase queries. It did not alter the production database, migration ledger, user accounts, or deployments. The staged migrations in this branch remain unreleased.
