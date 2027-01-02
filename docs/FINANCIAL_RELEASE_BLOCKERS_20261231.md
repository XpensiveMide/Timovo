# Financial release blockers — 31 December 2026

Scope: PR #136, development only. This record authorizes no production change.

## Required evidence before release

| Boundary | Required verification |
|---|---|
| Payout recipients | Inspect final ACL and revoke unnecessary authenticated privileges in a separately reviewed migration. Confirm effective TRUNCATE, REFERENCES, TRIGGER and MAINTAIN privileges are absent. |
| Dispute UPDATE | Inspect all effective UPDATE/ALL policies, WITH CHECK, table and column grants, role inheritance and helper ACLs. Verify revoked sessions and non-MFA admins cannot update; authorized paths retain intended scope. |
| Financial SELECT | Compare all effective policies and grants against final branch state, including PUBLIC and inherited roles. |
| Migration history | Reconcile duplicate versions and aliases; do not rewrite applied history or blindly replay unmatched files. |
| Full replay | Run intended migrations against isolated Supabase-compatible infrastructure and verify RLS, Auth, Storage and concurrency. |
| Live operation | Keep dispatch, refunds and payouts gated until separate operational and production approval. |

## Evidence rules

- Record exact commit and CI run for each result. A focused fixture is not complete schema replay.
- Use synthetic data only in tests. Production verification must be read-only and catalog-based until separately approved.
- Do not rely on policy names alone; PostgreSQL combines permissive policies with OR.
- Recheck security-definer function ownership, EXECUTE grants and service-role bypass boundaries.
- Require positive and negative test cases; do not weaken assertions to obtain a pass.
- Any privilege revocation must identify intended grants, dependencies, deployment ordering and recovery.

Status: BLOCKED. No production write, migration, merge or deployment authorized by this document.
