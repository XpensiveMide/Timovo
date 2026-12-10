# TIMOVO Database Catalog and Advisor Snapshot — 2026-12-09

## Scope
Read-only catalog counts and Supabase security/performance advisor results for project `xgtqeoeuxlvqwyqyolki`. No user-row contents were queried. Findings are a point-in-time snapshot.

## Catalog counts
- Public base tables: 15
- Public RLS policies: 34
- Public non-internal triggers: 19
- Public functions: 36
- Storage buckets: 2

These counts are useful for future schema comparison but are not a schema dump or backup.

## Security advisor findings
1. 17 `SECURITY DEFINER` functions are executable by the `authenticated` role. The advisor flags this for review. Earlier code review found authorization guards in inspected functions, but this does not replace role-based behavioral testing. Do not bulk revoke EXECUTE or change these functions to SECURITY INVOKER: legitimate RPCs may stop working. Test each function with synthetic passenger, driver, unrelated user and admin identities in an isolated environment first.
2. Supabase Auth leaked-password protection is disabled. Enabling it is a security-hardening decision to schedule after recovery/backup and verify the dashboard configuration. No setting was changed.

Advisor reference:
- SECURITY DEFINER RPC warning: https://supabase.com/docs/guides/database/database-linter?lint=0029_authenticated_security_definer_function_executable
- Leaked-password protection: https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection

## Performance advisor findings
- One foreign key on `trip_payment_attempts.payer_id` lacks a covering index.
- Sixteen indexes were reported as unused at the time of inspection. Do not remove them based only on this snapshot; early-stage traffic and infrequent workflows can make valid indexes appear unused.
- Four tables have multiple permissive SELECT policies for authenticated users: `admin_users`, `driver_verification_documents`, `trip_reviews`, and `trip_safety_reports`. Multiple permissive policies combine with OR semantics; review the intended access paths and test effective access before considering consolidation.

Advisor reference:
- Unindexed foreign keys: https://supabase.com/docs/guides/database/database-linter?lint=0001_unindexed_foreign_keys
- Unused indexes: https://supabase.com/docs/guides/database/database-linter?lint=0005_unused_index
- Multiple permissive policies: https://supabase.com/docs/guides/database/database-linter?lint=0006_multiple_permissive_policies

## Recommended sequence
1. Complete full database, Auth and Storage backup and verify a restore before any production hardening.
2. In an isolated environment, run the role-based authorization matrix against all authenticated-callable SECURITY DEFINER RPCs.
3. Review the four multiple-permissive-policy tables with explicit access tests.
4. Measure query plans and representative workload before adding the missing index or removing any unused index.
5. Enable leaked-password protection only after confirming compatibility and recovery readiness.

## Safety boundary
Read-only inspection only. No policies, functions, indexes, triggers, Auth settings, data, secrets, Storage objects, Edge Functions, deployments or infrastructure were changed. No tests, backup or restore were executed.
