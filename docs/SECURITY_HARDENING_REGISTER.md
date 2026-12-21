# TIMOVO security hardening register

Last checked: 21 December 2026
Project: existing TIMOVO Supabase production project (read-only inspection)
Status: findings recorded; no production settings, policies, functions, data, or secrets changed.

## Verified advisor findings

### Authentication
- **Leaked-password protection is disabled.** This is a launch blocker. Enable it in Supabase Auth only after reviewing the setting and confirming the change will not lock out existing users; then test signup, password change, and recovery.
- Do not weaken password rules or change session settings as a shortcut.

### SECURITY DEFINER RPCs
- The advisor reports one anonymous-callable SECURITY DEFINER function: `public.get_public_trip_share(text)`.
  - This is an intentional bearer-link endpoint in the existing product design. It must remain narrowly scoped to a valid, unexpired, unrevoked trip-share token, return only the public trip fields and a sufficiently fresh driver location, and never expose passenger identity, contact data, or unrelated trips.
  - Test valid, invalid, expired, revoked, completed-trip, stale-location, and token-guessing cases before deciding whether its grants or implementation need changes.
- The advisor reports 50 SECURITY DEFINER functions executable by authenticated users.
  - This is not proof that all 50 are vulnerable. Several are intended authenticated RPC endpoints for booking, dispatch, trip lifecycle, trusted contacts, support, payments, refunds, and admin operations.
  - Review each function's body, fixed/empty search_path, explicit auth.uid() ownership checks, admin/MFA checks where required, input validation, row locking, and least-privilege EXECUTE grants.
  - Do not revoke EXECUTE globally or replace SECURITY DEFINER with SECURITY INVOKER in bulk. That could break required product workflows or change the security boundary.
  - Produce a function-by-function disposition: keep with documented authorization, narrow grants, move to a private schema, or redesign. Test every changed RPC with passenger, driver, ordinary authenticated, AAL1 admin, AAL2 admin, and anonymous sessions as applicable.

### Private-schema RLS notices
The advisor reports five private tables with RLS enabled and no policies:
- `private.timovo_booking_pickup_codes`
- `private.timovo_driver_location_write_guard`
- `private.timovo_driver_weekly_goals`
- `private.timovo_trip_share_tokens`
- `private.timovo_trusted_contacts`

No direct policies can be intentional when access is exclusively through carefully scoped SECURITY DEFINER functions. Verify schema exposure, table grants, function access paths, and owner/role privileges. Do not add broad policies just to silence the advisor.

### Performance notices
- The performance advisor reports 43 unused indexes.
- Unused does not mean unnecessary, particularly on low-traffic systems or indexes supporting rare safety, authorization, expiry, and operational paths.
- Do not drop indexes from advisor output alone. Review each index against query plans, foreign-key maintenance, RPC filters/orderings, and expected workload. Use staging and compare plans before any removal.

### Health
- The health advisor returned no findings at the time of this check.

## Release checklist

- [ ] Enable leaked-password protection and test signup, password change and recovery.
- [ ] Export a complete inventory of SECURITY DEFINER function signatures, definitions, owners, search_path settings and grants.
- [ ] Review all flagged RPC bodies individually and record authorization evidence.
- [ ] Verify public trip-share token protections with negative and expiry tests.
- [ ] Verify private schema exposure and grants for the five RLS/no-policy tables.
- [ ] Review unused indexes without removing any until query-plan evidence supports removal.
- [ ] Re-run security, performance and health advisors after approved fixes.
- [ ] Run role-based regression tests against an isolated staging database.
- [ ] Obtain explicit owner approval before production auth-setting changes, migrations, function grants, or deployments.

## Safety boundary

This audit was read-only. It did not modify Supabase Auth settings, database schema, function definitions, grants, RLS policies, Storage, user records, payment settings, Cloudflare configuration, or the live website. No production fix is claimed until it has been applied with authorization and verified.


## Cloudflare account and Pages preview audit — 21 Dec 2026

Read-only inspection of the connected Cloudflare account and the existing TIMOVO Pages project:

### Account access
- Account-level `enforce_twofactor` is `false`; two-factor authentication is not currently enforced for account members.
- Treat this as a launch security blocker for owner/admin access. The owner should enroll and verify a second factor and recovery method before enforcement is enabled for the account. Do not toggle enforcement blindly because it can lock out account members.

### Production and preview separation
- Existing Pages project: `timovo`; production branch: `main`; production hostname: `timovo.pages.dev`.
- Current production deployment remains on the existing main-branch release. No production deployment was created during this audit.
- Preview mode is `custom`. The configured preview branch allow-list does not include `integrated-platform-baseline`; Cloudflare marked the latest branch deployment as skipped with reason `branch_config`.
- The repository's browser client contains the existing Supabase project URL and publishable client key. A Pages preview therefore points at the live Supabase project unless an isolated staging configuration is deliberately introduced.
- The frontend detects non-production `*.timovo.pages.dev` hosts and displays a development-preview warning; it blocks sign-in, registration, password reset, profile edits/uploads, and several personal-data actions. This is a visual-review guard, not a database isolation boundary or proof that every write path is blocked.
- The separate `timovo-preview` Pages project is configured for the `prelaunch/**` folder, with deployments disabled. It is not an active staging environment.

### Required before enabling a branch preview
- Create/use an isolated Supabase staging project with synthetic accounts and non-production secrets.
- Verify all preview code paths are prevented from writing to production; do not rely only on a banner or front-end guards.
- Only then approve adding the development branch to the Pages preview allow-list and validate the resulting deployment.
- Recheck Cloudflare account MFA enrollment and recovery before enforcing account-wide two-factor authentication.

No Cloudflare settings, Pages branch filters, domains, deployments, Supabase settings, production data, or secrets were changed during this audit.
