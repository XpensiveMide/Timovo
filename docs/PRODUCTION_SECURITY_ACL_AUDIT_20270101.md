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

## Follow-up finding: one authenticated RPC lacks the active-session guard in production

A second read-only catalog check compared the live function bodies against the expected session-guard contract:

- 80 public SECURITY DEFINER functions are executable by authenticated.
- 79 should require the active TIMOVO session; the intentional public bearer-token trip-share resolver is the single exception.
- 78 of those 79 contain `private.timovo_session_is_active()`.
- The one missing function is `public.fairfare_consume_route_quota()`.

The live function checks only whether `auth.uid()` is non-null before consuming its per-user route quota. It does not check that the JWT session is still the currently active TIMOVO session. This is a stale-session authorization gap for quota consumption; it is not evidence that a user can access another user's data or bypass the quota.

The branch contains the corrective migration `supabase/migrations/20261230140000_require_active_session_for_route_quota.sql`. The live Supabase migration registry does not contain version `20261230140000`, consistent with the function body observed in production. The migration must not be represented as deployed.

The isolated schema-replay workflow previously omitted this follow-up migration. It has now been updated to apply it to the disposable schema snapshot and assert that:
- the routine contains the active-session check;
- authenticated EXECUTE remains available;
- anon EXECUTE remains denied.

The updated workflow is awaiting its fresh run. This is a branch-side test correction only. No production grant, function, schema, or migration registry was changed. Before any future production migration, this correction requires review, staging verification, a rollback/recovery plan, and separate explicit production authorization.

## Follow-up admin RPC source-pattern inventory

A read-only catalog scan enumerated 28 authenticated-executable public functions whose names begin with `admin_` or contain `admin`. All 28 function bodies contain the expected active-session guard, an MFA/AAL2 reference, and an `auth.uid()` identity reference. This is a static source-pattern inventory, not proof that each branch enforces the correct admin role, MFA assurance level, object scope, or denial behavior at runtime. Row-lock markers were also present on the expected mutation routines, but the absence of a row lock on a read-only listing routine is not itself a defect.

The five previously reviewed high-impact refund, payout, and compensation routines remain separately source-reviewed. The remaining 80 authenticated-executable SECURITY DEFINER functions still need per-function classification and isolated positive/negative authorization tests; do not treat a matching string as sufficient evidence of authorization correctness.

### Shared administrator MFA assertion source review

The live `public.assert_admin_mfa()` helper was inspected directly. It uses an empty search path, rejects a missing authenticated identity, requires JWT assurance level `aal2`, and checks membership in `public.admin_users`. The 28 admin-related functions inventoried above reference this shared helper or an equivalent MFA assertion. This strengthens the static review, but does not replace isolated tests using non-admin, AAL1 admin, AAL2 admin, stale-session and cross-object inputs. Those runtime authorization tests remain open.
