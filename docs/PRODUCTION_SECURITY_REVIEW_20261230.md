# TIMOVO Production Security Review — 2026-12-30

## Scope and method

This review records read-only observations from the connected Supabase production project on 2026-12-30. No production SQL, policy, function, Auth setting, or payment operation was changed. Findings are not a substitute for staging validation.

## Confirmed direct-table policy observations

The following policies were returned by `pg_policies`:

| Table | Policy | Observed predicate / concern |
|---|---|---|
| `driver_cancellation_compensations` | `driver_reads_own_cancellation_compensation` | `driver_id = auth.uid()`; no active-session predicate in this policy |
| `driver_payment_disputes` | `driver_read_own_payment_disputes` | ownership predicate only |
| `driver_payout_ledger` | `driver_reads_own_payout_ledger` | ownership predicate only |
| `driver_payout_ledger` | `admin_reads_payout_ledger` | admin membership predicate; no MFA or active-session predicate in this policy |
| `driver_payout_recipients` | `driver_reads_own_payout_recipient` | ownership predicate only |
| `driver_payout_transfers` | `driver_reads_own_payout_transfers` | ownership predicate only |

The refund table has a restrictive active-session policy for ALL commands, and a permissive SELECT policy for passenger ownership or administrator membership plus AAL2. PostgreSQL combines permissive policies with OR and restrictive policies with AND; therefore the active-session restriction still applies to rows allowed by the SELECT policy. The effective policy set must be evaluated as a whole, not by reading either policy alone.

## Function and Auth linter observations

The Supabase security linter reported:
- One anonymous-executable SECURITY DEFINER function: `public.get_public_trip_share(text)`.
- 80 SECURITY DEFINER functions executable by the authenticated role.
- Leaked-password protection disabled.

These are review findings, not proof that every function is exploitable. SECURITY DEFINER RPCs may be intentionally exposed when their bodies enforce authorization. Review each function's body, caller requirements, search_path, grants, and data returned before changing EXECUTE privileges.

The inspected `get_public_trip_share(text)` implementation requires a 64-character lowercase hexadecimal token, hashes it, checks expiry/revocation and active trip status, and returns trip details plus only recent driver location. Anonymous access may be an intentional passenger-approved share-link feature. Preserve this feature unless a separate abuse/privacy review demonstrates a defect; consider rate limiting, token entropy/lifecycle, minimal response fields, and monitoring.

The inspected admin payout-claim and refund functions enforce an active TIMOVO session, admin membership, and AAL2 before sensitive actions. Do not revoke authenticated execution indiscriminately: the application may depend on these guarded RPCs.

## Remediation sequence

1. In a disposable/staging Supabase database, apply the branch's active-session and MFA policy migrations for the affected financial tables.
2. Verify the helper `private.timovo_session_is_active()` exists, is correctly secured, and returns false for revoked/other-device sessions.
3. Test each table as: anonymous user, ordinary passenger, owning driver with active session, owning driver with revoked session, non-owning driver, admin at AAL1, admin at AAL2, and service role only where explicitly required.
4. Test both direct table access and the intended RPC paths. Confirm RLS policy composition and ensure no permissive policy bypasses required restrictions.
5. Review all 80 authenticated SECURITY DEFINER functions in batches, prioritizing payout, refund, compensation, admin, identity/document, and driver-availability operations. Confirm explicit authorization checks, fixed search_path, minimal grants, and safe return data.
6. Review public trip sharing as a deliberate public capability; test invalid, expired, revoked, reused, and valid tokens, plus location freshness and response minimization.
7. Enable leaked-password protection through the Auth configuration after checking rollout impact and communicating any sign-in consequences.
8. Run Supabase security/performance advisors and application integration tests in staging. Reconcile migration history and production schema before requesting approval for any production migration.

## Release gate

Do not enable real-money payouts/refunds or declare public launch readiness until staging proves the financial access controls, refund idempotency/reconciliation, payout recipient integrity, and session revocation behavior. Production changes require explicit approval and a reviewed rollback plan.

## Change record

Documentation-only addition to the TIMOVO development branch. No production resources were modified.


## Follow-up policy-to-migration reconciliation (2026-12-30)

A second read-only comparison was made between the four branch migrations and current production `pg_policies`.

- The branch contains migrations for payout-ledger, payout-transfer, dispute, and compensation reads.
- Production still shows the original ownership/admin predicates for these tables. The reviewed migrations have not taken effect in the inspected production schema.
- `driver_payout_recipients` also has a direct driver SELECT policy with only `driver_id = auth.uid()`. No corresponding recipient-policy migration was found among the four reviewed files. Add it to the migration plan.
- Production has no `admin_reads_payout_transfers` policy in the inspected result. Validate whether direct administrator reads are needed; if not, prefer the guarded admin RPC rather than adding another direct-read path.
- The refund table has a RESTRICTIVE active-session policy and a PERMISSIVE passenger/admin SELECT policy. PostgreSQL combines permissive policies with OR and restrictive policies with AND, so active-session validation remains required.

### Staging acceptance tests

For ledger, transfers, recipients, disputes, and compensation, prove owning-driver access with an active session, denial after session revocation, denial to other drivers and ordinary passengers, and administrator AAL1 denial/AAL2 access only where direct admin access is intentionally retained. Check that no other permissive policy restores access.

Do not apply these changes to production until staging tests pass, migration history is reconciled, and explicit production-change approval is obtained.
