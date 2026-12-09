# TIMOVO postgres-created future-table default ACL proposal

Date: 2026-12-09  
Project: `xgtqeoeuxlvqwyqyolki`  
Branch: `feature/timovo-live-trip-map`  
Status: **Review-only proposal; not applied**

## What this review established

The live project catalog shows all 15 current application tables in `public` are owned by `postgres`. The public schema default ACL contains separate entries for `postgres` and `supabase_admin`. Both currently grant broad default table privileges to API roles, but Supabase documents that `postgres` cannot change `supabase_admin`'s defaults: Supabase reserves that internal role and its defaults apply to objects created by that role.

The Supabase knowledge-base guidance says to control future objects created by your own role, such as `postgres`, with role-specific `ALTER DEFAULT PRIVILEGES`. It also notes that changing defaults affects only objects created after the change; existing objects keep their current grants. This matches the catalog observation that current application tables are owned by `postgres`.

## Proposed narrow change

For objects created by `postgres` in schema `public`, remove automatic table grants to `anon` and `authenticated`:

```sql
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM anon, authenticated;
```

This does not remove existing grants from current tables. It does not change `supabase_admin` defaults, `service_role` defaults, sequence defaults, function EXECUTE defaults, RLS policies, schema privileges, or any current object ACL.

Every future application-table migration must then deliberately:
1. Create the table.
2. Enable RLS.
3. Add the exact owner/role policies.
4. Grant only the required table privileges to `anon` or `authenticated` (normally only authenticated, and only if the app needs it).
5. Add regression tests for permitted and forbidden users.

## Why supabase_admin is excluded

Supabase's current knowledge-base article explicitly says the `postgres` role cannot change `supabase_admin` default privileges because it is a reserved internal role and role membership is restricted. Do not try to alter it in an application migration. The catalog confirms the two roles have separate default ACL entries and that `postgres` is not a member of `supabase_admin`.

## Why sequences and functions are excluded

Default sequence grants and default function EXECUTE grants are separate security surfaces. In particular, new public functions can inherit EXECUTE privileges, and TIMOVO has RPC functions used by existing app flows. They require a separate inventory and test plan. Do not bundle them into a table-only patch.

## Files prepared

- [Forward proposal SQL](https://github.com/XpensiveMide/Timovo/blob/feature/timovo-live-trip-map/docs/proposals/TIMOVO-POSTGRES-FUTURE-TABLE-DEFAULT-PRIVILEGE-PROPOSAL-REVIEW-ONLY-2026-12-09.sql)
- [Rollback SQL](https://github.com/XpensiveMide/Timovo/blob/feature/timovo-live-trip-map/docs/proposals/TIMOVO-POSTGRES-FUTURE-TABLE-DEFAULT-PRIVILEGE-ROLLBACK-REVIEW-ONLY-2026-12-09.sql)

The rollback restores the observed prior defaults for `postgres)-created tables only. It does not revert grants on existing tables.

## Test plan (must happen in isolation)

- [ ] Obtain a verified backup and successfully restore it.
- [ ] Obtain explicit approval for an isolated test project/branch and its cost.
- [ ] Confirm migration execution runs as `postgres` and newly created tables are owned by `postgres`.
- [ ] Capture current default ACLs before the test.
- [ ] Apply the proposed statement in the isolated database.
- [ ] Create a disposable table as `postgres` in `public`.
- [ ] Confirm `anon` and `authenticated` receive no automatic table grants.
- [ ] Explicitly grant a test role the minimum required privileges and verify those grants.
- [ ] Verify RLS is enabled and test allowed and denied access with real API identities.
- [ ] Confirm sequence and function defaults remain unchanged.
- [ ] Apply rollback and create a second disposable table to confirm the old defaults are restored.
- [ ] Confirm pre-existing table ACLs were unchanged throughout.

## Important workflow constraint

Supabase's installed skill requires creating migration files using `supabase migration new <name>` in a local project workspace. The user is currently working from an iPhone and no local CLI workspace is available. Therefore these SQL files are stored under `docs/proposals/`, not `supabase/migrations/`, and must not be treated as executable migration history.

Supabase CLI v3 database commands target local by default; hosted changes require explicit `--remote` and confirmation. No CLI or database mutation was run in this task.

## Change record

Only two review-only SQL proposal files and this report were added to `feature/timovo-live-trip-map`. No database changes, migration ledger changes, branches, paid resources, deployments, secrets, Auth settings, Storage objects, or production changes were made.

## References

- Supabase KB: [Can't change the default privileges of supabase_admin in the public schema](https://supabase.com/kb/troubleshooting/cant-change-the-default-privileges-of-supabase_admin-in-the-public-schema-448af9)
- Supabase CLI v3: [Migrating to Supabase CLI v3](https://supabase.com/docs/guides/local-development/cli/migrating-to-v3)
- Supabase CLI: [migration new](https://supabase.com/docs/reference/cli/global-flags)
