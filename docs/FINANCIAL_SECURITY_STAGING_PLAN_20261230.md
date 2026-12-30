# TIMOVO Financial Security — Migration Reconciliation & Staging Plan

Date: 2026-12-30

## Environment facts checked

- Connected Supabase production project: `xgtqeoeuxlvqwyqyolki`.
- The migration history returned by Supabase currently ends at version `20261223065554` (`improve_scheduled_reminder_reliability`).
- The GitHub development branch contains later financial access-policy migrations dated 2026-12-29 and 2026-12-30. They are not present in the production migration history returned by Supabase.
- Supabase branch listing returned only the default `main` branch. No isolated staging branch/database is currently available through this project connection.
- Therefore no staging application or migration execution has been claimed, and no production changes have been made.

## Migration candidates requiring staged validation

1. `20261229070000_require_mfa_for_direct_admin_payout_ledger_reads.sql`
2. `20261229080000_require_mfa_for_direct_payout_transfer_reads.sql`
3. `20261229090000_require_mfa_for_direct_payment_dispute_reads.sql`
4. `20261229100000_require_active_session_for_compensation_reads.sql`
5. `20261230110000_require_active_session_for_payout_recipient_reads.sql`

Before applying, inspect the complete migration set and reconcile every filename/version against the actual migration ledger. Confirm there are no timestamp collisions, missing dependencies, or migrations that assume a schema state not present in the target database.

## Policy-specific review items

- Payout ledger: driver self-read must require ownership and an active session; direct admin reads, if retained, must require admin membership, AAL2, and an active session.
- Payout transfers: driver self-read must require ownership and an active session. Decide whether administrators need direct table reads or should use the existing guarded admin RPC.
- Payment disputes: driver self-read must require ownership and an active session; admin mutations must require admin membership, AAL2, and an active session. Verify all command policies, grants, and RPCs together.
- Cancellation compensation: driver self-read must require ownership and an active session. Admin review should remain through the guarded review workflow unless a separately justified read policy is designed.
- Payout recipients: driver self-read must require ownership and an active session. Verify recipient changes remain restricted to the intended onboarding/update RPCs and cannot be directly altered by clients.

## Required staging test matrix

Use synthetic accounts and synthetic financial records only. Do not copy production personal or payment data into staging.

| Actor / state | Expected direct-table result |
|---|---|
| Anonymous | No financial rows |
| Ordinary passenger | No driver financial rows |
| Owning driver, active session | Own permitted rows only |
| Owning driver, revoked session | No rows |
| Non-owning driver | No rows belonging to another driver |
| Admin, AAL1 | No privileged direct access |
| Admin, AAL2 + active session | Only explicitly approved admin reads/actions |
| Admin, revoked session | No privileged access |
| Service role | Only explicitly documented server-side workflows |

Run tests against each of the five tables and all relevant RPCs. Also test multiple sessions, session replacement/revocation, malformed or absent session claims, and policy composition (permissive OR plus restrictive AND). Confirm that table grants do not bypass the intended RLS design and that no other permissive policy restores access.

## Release gates

- A dedicated staging environment exists and is isolated from production.
- Migration versions and dependencies are reconciled before execution.
- All migration SQL is reviewed for idempotency and rollback/recovery implications.
- The staging matrix passes with synthetic records.
- Security and performance advisors are reviewed after migration.
- Application flows for driver payout setup, earnings visibility, dispute intake/review, and compensation visibility pass integration tests.
- Production rollout has a written rollback plan and receives explicit owner approval.

## Explicit non-actions

No production migration was applied. No Supabase project or branch was created. No production data was copied. No payout, refund, or transfer was initiated. This document is a development-branch planning artifact only.


## Additional production grant audit — payout recipients

A read-only `information_schema.role_table_grants` inspection found that `authenticated` has SELECT, REFERENCES, TRIGGER, and TRUNCATE privileges on `public.driver_payout_recipients`. No authenticated INSERT, UPDATE, or DELETE grant appeared in the result.

This is a material least-privilege issue: PostgreSQL TRUNCATE is not governed by row-level security. The development branch therefore adds `20261230120000_revoke_excess_payout_recipient_table_privileges.sql`, which revokes INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, and TRIGGER from `authenticated`, leaving the existing SELECT grant in place. The intended controlled onboarding/update path must be verified through its SECURITY DEFINER RPCs and integration tests before any environment applies the migration.

The other four audited financial tables showed only SELECT for `authenticated` in the same grant query. The service_role grants are expected to be privileged and must remain server-side; never expose the service-role key to clients.

Staging acceptance must include:
- Authenticated direct SELECT remains subject to RLS and active-session checks.
- Authenticated direct INSERT/UPDATE/DELETE/TRUNCATE/REFERENCES/TRIGGER are denied.
- Intended payout-recipient onboarding and update RPCs still work for the owner, reject another driver, and reject revoked sessions.
- Server-side payout processing remains functional without exposing service-role credentials.


## Additional SECURITY DEFINER execution audit — scheduled reminders

A read-only inspection found `private.notify_scheduled_booking_participants()` is SECURITY DEFINER, has an empty search_path, and is invoked by the active `pg_cron` job `timovo-scheduled-trip-participant-reminders` every minute. It is not attached to a trigger. The `authenticated` role has USAGE on the private schema, while the function had default function ACLs; PostgreSQL grants EXECUTE to PUBLIC by default unless revoked. This made the scheduler routine callable by signed-in clients despite not being a client workflow.

The branch now adds `20261230130000_restrict_scheduled_booking_reminder_function_execute.sql`, revoking EXECUTE from PUBLIC, anon, and authenticated. The function owner and scheduler execution path should retain the ability to run it. Verify the cron job still succeeds after the migration in staging and that direct authenticated RPC invocation is denied.

This finding reinforces that private-schema functions still need explicit EXECUTE grants when the schema is accessible to a client role. Audit all SECURITY DEFINER routines for both schema USAGE and effective EXECUTE privileges; the function-level linter alone does not tell whether a role can reach a private-schema function.


## Additional RPC review — session and state-transition checks

The 2026-12-30 production function-body audit confirmed active-session and role checks on sampled payout/refund admin RPCs, driver dispute/earnings RPCs, nearby-driver lookup, and trip/parcel state transitions. See docs/PRODUCTION_SECURITY_REVIEW_20261230.md for the inspected function names and details.

One concrete follow-up is public.fairfare_consume_route_quota(): it is SECURITY DEFINER and authenticated-executable, but only rejects a null auth.uid() and does not call private.timovo_session_is_active(). Its sibling motorcycle monthly quota function does enforce active-session validation. Review every caller before changing this helper, then test revoked/replaced sessions in staging. This helper updates quota state, so the observed gap is a session-consistency issue rather than evidence of direct payout-data exposure.

Also test a driver whose licence or motorcycle/vehicle documents expire or are revoked after parcel rider assignment but before pickup/completion. The inspected parcel transition RPC checks active session, approved driver, assigned express motorcycle booking, legal status transitions, and recipient PIN attempts, but does not visibly re-check current licence/document validity within that function body.
