# TIMOVO live default-privilege and PUBLIC-function ACL audit — 2026-12-07

Status: live read-only inspection. No production changes.

## Executive finding

A second, broader issue was identified while tracing the authenticated table-level grants: the live database has permissive **default privileges** for objects created in the `public` schema by both `postgres` and `supabase_admin`.

For both owner roles, the current default ACLs grant:

- New tables: all table privileges (`arwdDxtm`) to `anon` and `authenticated`.
- New functions: EXECUTE (`X`) to `anon` and `authenticated`.
- New sequences: USAGE, SELECT, and UPDATE (`rwU`) to `anon` and `authenticated`.

This means future tables, functions, and sequences created by those owner roles can inherit broad client privileges unless a migration explicitly overrides them. This is a default-privilege configuration finding; it does not mean every existing table currently has those grants.

## Existing-object checks

The live explicit table-grant inventory currently shows:

- No direct `anon` table grants in the inspected public application tables except `service_cities SELECT`.
- `authenticated` has only SELECT on `admin_users`, profiles, service cities, payment attempts, and trip updates; INSERT/SELECT on bookings, offers, drivers and vehicles.
- `authenticated` has all table-level privileges on driver locations, driver verification documents, notifications, trip messages, trip reviews, and trip safety reports. This includes TRUNCATE, TRIGGER, REFERENCES, DELETE, UPDATE, INSERT and SELECT.
- RLS is enabled on every public application table inspected in the previous audit. RLS does not filter TRUNCATE.
- Public schema ACL currently grants USAGE to anon/authenticated but not CREATE. This is materially different from granting CREATE.
- The three existing public functions whose explicit ACL includes PUBLIC EXECUTE are `protect_driver_status()`, `protect_profile_role()`, and `validate_new_booking()`. They are trigger functions, not ordinary callable application RPCs. The 17 SECURITY DEFINER RPCs reviewed in the prior audit had PUBLIC and anon EXECUTE denied, and fixed empty search_path.

## Risk interpretation

1. **Future-function exposure:** New functions created by the affected owner roles inherit EXECUTE for anon/authenticated unless the migration explicitly revokes it. For SECURITY DEFINER functions, this can create an unintended API surface if authorization checks are missing.
2. **Future-table exposure:** New tables inherit broad table privileges for anon/authenticated. RLS still needs to be enabled and policies configured, but RLS is not a substitute for least-privilege grants and does not protect TRUNCATE.
3. **Future-sequence exposure:** New sequences inherit privileges that may be unnecessary for client roles.
4. **Existing broad grants:** Six existing authenticated tables have excessive table privileges, including TRUNCATE. This is separate from default privileges and needs its own targeted cleanup.

## Recommended remediation — prepare as a reviewed migration, do not run yet

For each affected object owner (`postgres` and `supabase_admin`), evaluate a migration equivalent to:

- Revoke default table privileges from `anon` and `authenticated` in `public`.
- Revoke default sequence privileges from `anon` and `authenticated` in `public`.
- Revoke default function EXECUTE from `anon` and `authenticated` in `public`.
- Explicitly grant only the minimum required privileges on each new client-facing table, sequence, and RPC.
- Ensure every new exposed table has RLS enabled and policies are created before the table is exposed.
- Keep trusted backend/service-role access distinct from browser access.

Important implementation cautions:

- PostgreSQL default privileges are scoped to the role that creates an object. A change for `postgres` does not automatically change objects created by `supabase_admin`, and vice versa.
- Existing object ACLs are not retroactively changed by altering default privileges.
- Default privileges are not inherited from roles the way ordinary role membership privileges are; verify the actual object creator used by migrations and dashboard operations.
- Do not revoke client grants from existing tables in bulk. Preserve the live app's required booking, driver offer, location, chat, notification and profile paths.
- Do not apply a blanket revoke to every existing function: inventory actual RPCs, trigger functions and callers first.
- Confirm Supabase platform-managed objects and migration tooling remain functional after any default-ACL change.

## Required verification before production change

1. Confirm which role actually creates tables/functions/sequences in the project's migration workflow.
2. Build a disposable test schema or non-production project using the same owner roles.
3. Create representative test table, sequence, invoker function and SECURITY DEFINER function after the proposed default-ACL change.
4. Inspect resulting ACLs with `aclexplode` and verify anon/authenticated receive no implicit privileges.
5. Explicitly grant the intended privileges and verify client-facing paths still work.
6. Run Supabase security advisors.
7. Back up production and successfully restore into a disposable environment before production rollout.
8. Deploy the grant/default-ACL migration in a controlled window and immediately verify effective privileges and core application flows.

## Release decision

This is a configuration hardening issue, not proof of a currently exploitable anonymous data leak. Existing object permissions and function ACLs must be assessed individually. The permissive defaults create avoidable future risk and should be corrected before public launch.

No production ACL, policy, schema, function, data, Auth setting, or deployment was changed. This remains a read-only audit. Dynamic two-account authorization tests and a verified backup/restore are still outstanding.
