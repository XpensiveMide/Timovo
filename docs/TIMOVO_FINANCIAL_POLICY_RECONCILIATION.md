# Financial RLS production reconciliation — release gate

Scope: the five financial tables identified by the 31 December read-only audit. This is a review record, not authorization to execute SQL or deploy.

## Evidence baseline

- Isolated PostgreSQL workflow 53002725876, commit f6aa5a0a0147ba6e8f8d999a5d3c27a444b3eefa: payout-ledger/financial-table and payment-dispute RLS integration steps passed.
- Migration inventory records unmatched branch names and duplicate-version debt; complete replay remains blocked.
- Passing isolated tests does not establish live policy equivalence, migration applicability, or operational readiness.

## Per-table review ledger

| Table | Recorded production gap | Candidate branch evidence (not proof of applicability) | Required live read-only verification |
|---|---|---|---|
| driver_payout_ledger | Active-session guard missing; admin AAL2 also missing | 20261229070000; 20261231004000 | All SELECT policies, roles, grants, active-session and AAL2 predicates |
| driver_payout_transfers | Active-session guard missing | 20261229080000; 20261231004000 | All SELECT policies, roles, grants, active-session and AAL2 predicates |
| driver_payout_recipients | Active-session guard missing | 20261229150000; 20261230110000; 20261230120000; 20261231004000 | Driver and admin policies separately, effective grants, later migration precedence |
| driver_payment_disputes | Active-session guard missing | 20261229090000; 20261231004000 | SELECT and UPDATE policies, role grants, active-session and admin AAL2 |
| driver_cancellation_compensations | Active-session guard missing | 20261229100000; 20261231004000 | All SELECT policies, roles, grants and active-session predicate |

## Required release evidence

1. Record fresh read-only catalog output for RLS enabled/forced, pg_policies (including permissive/restrictive and role arrays), table and column grants, role inheritance, and relevant helper function definitions and ACLs. Redact identifiers and never export customer rows.
2. Compare every effective live predicate and grant with the exact final branch definitions; account for OR-combined permissive policies, PUBLIC, inherited roles, service-role bypass and security-definer helpers. Do not assume a named policy is the only effective path.
3. Map each candidate migration to registry records and dependencies; classify each effect as represented, missing, superseded or unresolved. Preserve applied history. Resolve duplicate versions through a separately reviewed strategy before proposing deployment.
4. Extend isolated tests where needed to cover anonymous, unrelated, revoked-session, owner, MFA/non-MFA admin and service-role boundaries; verify both positive and negative paths and any affected RPCs. Run full isolated replay after version reconciliation.
5. Prepare a per-migration rollout and verification plan with independent review, rollback/forward-fix considerations and post-change read-only checks. Obtain explicit production approval before any write. Never use production as a replay target.

Status: evidence review required; no production change authorized or performed by this record.

## Fresh production catalog verification (31 December, read-only)

Live pg_policies returned six permissive SELECT policies across the five tables, all TO authenticated. All five tables have RLS enabled and FORCE RLS disabled. Owner policies use only driver_id = auth.uid() (disputes uses a scalar subquery); ledger admin policy checks only admin_users membership, without explicit AAL2 or active-session predicate. No additional policy was returned for any of these tables. No customer rows queried.

Table ACLs: authenticated has SELECT only on ledger, transfers, disputes and compensation; payout recipients additionally grants authenticated TRUNCATE, REFERENCES, TRIGGER and MAINTAIN. These are excessive table privileges requiring separate reviewed revocation; RLS does not govern TRUNCATE. No column-level ACL entries returned. Service_role has BYPASSRLS and full table privileges on all five; anon/authenticated do not have BYPASSRLS. No direct role memberships returned for these three roles. Service role is a trusted server boundary, not a client role.

Release decision: BLOCKED. Candidate branch migrations remain unverified against complete production history. Recipient excess privileges require explicit removal plan and regression coverage. Production was not changed.
