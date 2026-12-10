# TIMOVO default-privilege inheritance review

Date: 2026-12-09  
Project: `xgtqeoeuxlvqwyqyolki`  
Branch: `feature/timovo-live-trip-map`  
Status: **Read-only review; no default ACL changes applied**

## Executive finding

The existing migration `20261207085458_apply_least_privilege_public_table_grants.sql` revokes broad grants from tables that exist at migration time and then restores a small set of explicit grants. It does not use `ALTER DEFAULT PRIVILEGES`.

A read-only scan of all 39 rows in the hosted migration ledger found zero migrations containing `ALTER DEFAULT PRIVILEGES`.

The live catalog currently contains schema-`public` default ACL entries for two object-creating roles: `postgres` and `supabase_admin`. Both sets include broad default table grants to `anon`, `authenticated`, and `service_role`; default sequence privileges to those roles; and default function EXECUTE grants to those roles. These are defaults for future objects, not proof that every new object is exposed through the API: actual access also depends on schema usage, object grants, RLS, function security, and API exposure.

## Exact table-default finding

For both creator roles, default table ACLs include:
- `anon`: SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN
- `authenticated`: SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN
- `service_role`: same table privilege set

The default ACL also includes entries for the creator role itself.

This explains why a migration that revokes grants on all currently existing tables does not automatically protect tables created later. PostgreSQL default privileges are separate from current object ACLs.

## Exact sequence and function-default finding

For both creator roles:
- `anon`, `authenticated`, and `service_role` have default sequence SELECT, UPDATE, USAGE.
- `anon`, `authenticated`, and `service_role` have default function EXECUTE.

Do not bundle sequence or function default changes into a table-grant patch. Function EXECUTE is especially sensitive because TIMOVO has existing RPCs and application flows; changing defaults is not a substitute for auditing each function's explicit grants and authorization logic.

## Role and migration implications

- `postgres` is a non-superuser login role in this project and is a member of the API roles reported by the catalog.
- `supabase_admin` is a superuser login role and is not a member of `postgres` according to the catalog membership check.
- The two creator roles therefore cannot be assumed to be interchangeable for a future-default-privilege migration.
- A migration executed as `postgres` should not be assumed to be able to modify `supabase_admin`'s default ACLs. Do not try to alter a Supabase-managed superuser's defaults without a supported provider procedure.
- Existing table grants and defaults are separate. Narrowing an existing table's grants does not rewrite default ACLs; changing defaults does not retroactively narrow existing tables.

## Recommended design

1. Keep the previously prepared six-table authenticated-grant proposal separate.
2. For future application tables created by the supported migration owner, prefer a deny-by-default baseline for `anon` and `authenticated` table privileges, followed by explicit per-table grants in the same migration for the exact app operations needed.
3. Do not blindly revoke `service_role` defaults. First inventory actual server-side use and establish an explicit server-role policy.
4. Do not change default sequence or function privileges in this table-focused patch.
5. Do not attempt to alter `supabase_admin` defaults through an ordinary application migration. Ask Supabase/provider documentation or support for a supported approach if objects are genuinely created under that role and require remediation.
6. Inventory the owner and effective ACL of each newly created application object after every migration. A test migration in an isolated environment should create a disposable table, sequence and function under the actual migration owner, then inspect the effective grants.
7. Any default-privilege adjustment must have a tested rollback, and its effect on subsequent migrations must be verified before release.

## Test checklist before any change

- [ ] Verified full database backup and successful restore test.
- [ ] Isolated test project or branch approved explicitly, with cost understood.
- [ ] Confirmed the actual role used by the migration runner and object owner.
- [ ] Confirmed whether application objects are ever created by `supabase_admin`.
- [ ] Created disposable test objects under the actual supported migration role.
- [ ] Verified default table ACLs for `anon`, `authenticated`, and `service_role`.
- [ ] Verified explicit per-table grants are applied correctly after the default baseline.
- [ ] Verified sequence privileges independently.
- [ ] Verified function EXECUTE grants and RPC authorization independently.
- [ ] Verified RLS with real authenticated identities, including negative cross-user tests.
- [ ] Confirmed the Supabase API can still perform the intended app operations.
- [ ] Captured before/after ACL snapshots and rehearsed rollback.
- [ ] Completed mobile smoke tests for the affected application flows.

## Decision

**No default-privilege SQL is proposed for production in this review.** The `postgres` defaults are a candidate for a separately scoped migration-owner hardening exercise in an isolated environment. The `supabase_admin` defaults remain untouched pending a provider-supported procedure. Sequence and function defaults remain out of scope until separately audited.

## Change record

Only this report was added to the development branch. All database activity for this review was read-only catalog and migration-ledger inspection. No database ACL, migration ledger, schema, function, policy, secret, Storage object, deployment, or production configuration was changed.
