# TIMOVO production SECURITY DEFINER ACL spot-check — 1 January 2027

## Scope and method

Read-only catalog queries against the connected production Supabase project `Timovo` (PostgreSQL 17.12) inspected SECURITY DEFINER function counts, function-level EXECUTE privileges for `anon`, `authenticated`, and `service_role`, function-level configuration, and the private schema's USAGE grants. Function EXECUTE privilege counts are distinct from actual callability, which also requires schema USAGE. No function was invoked. No production object, grant, setting, row, secret, payment, dispatch state, or deployment was changed.

## Observed inventory

| Scope | SECURITY DEFINER functions | anon EXECUTE | authenticated EXECUTE | service_role EXECUTE | missing function config |
|---|---:|---:|---:|---:|---:|
| All non-system schemas | 158 | 2 | 86 | 121 | 0 |
| `public` schema | 129 | 1 | 80 | 117 | 0 |

The earlier advisor inventory of 80 authenticated-executable public RPCs remains consistent with the public-schema count. The broader database catalog includes private, storage and vault functions, so its total is larger.

## Anonymous and private-schema execution findings

1. `public.get_public_trip_share(p_token text)` is executable by anon and authenticated and is callable in the public schema. This is the intended passenger-shared trip-link resolver. The current source accepts only a 64-character lowercase hex token, compares its SHA-256 digest with stored token hashes, rejects revoked/expired links and ended trips, and returns driver coordinates only when the location timestamp is fresh. Retain only with ongoing privacy, expiry, revocation and runtime tests.
2. `private.notify_scheduled_booking_participants()` has the default PUBLIC EXECUTE ACL, so `has_function_privilege` reports EXECUTE for anon and authenticated. However, the `private` schema grants USAGE to authenticated but not anon. Therefore, authenticated has the schema permission needed to reach this routine through SQL, while anon is blocked at the schema boundary. The schema is not assumed to be exposed through PostgREST; this finding is not proof of an externally callable HTTP RPC. The scheduled cron job runs as postgres, so client EXECUTE is unnecessary.

The branch already contains `supabase/migrations/20261230130000_restrict_scheduled_booking_reminder_function_execute.sql`, which revokes EXECUTE from PUBLIC, anon and authenticated. This correction is branch-only and has not been applied to production. It must remain part of the reviewed forward migration set and be tested in isolated replay before any separately approved production migration.

## Configuration observations

All 158 inspected SECURITY DEFINER functions have a function-level `proconfig` entry; none were missing a function configuration. This is only a structural search_path/configuration check. It does not prove correct authorization, ownership, argument validation, concurrency safety or safe runtime behavior. The 86 authenticated-executable functions still require a function-by-function authorization evidence matrix and isolated runtime tests.

## Release status

- This is a point-in-time, read-only ACL spot-check, not a complete security audit or penetration test.
- No blanket EXECUTE revocation was attempted. Application RPC call paths must be preserved.
- No production grant or schema change was made.
- R0 (historical migration/source reconciliation), R2 (staging E2E) and R6 (production security/release review) remain open.
- PR #136 remains open, draft and unmerged. Production Cloudflare Pages and Supabase remain untouched.
