# Permissive SELECT Policy Warning Review — 2026-12-07

## Scope and method

Read-only inspection of `pg_policies` for the four public tables named by the current Supabase Security Advisor multiple-permissive-policy warning:

- `admin_users`
- `driver_verification_documents`
- `trip_reviews`
- `trip_safety_reports`

No SQL, policies, grants, schema, or production data were changed.

## Findings

### 1. `admin_users`: exact duplicate SELECT predicates

Both policies target `authenticated`, command `SELECT`, and use the identical predicate:

```sql
user_id = (select auth.uid())
```

Policy names:
- `Admins can view their own admin record`
- `Users can verify their own admin membership`

These policies currently grant the same row visibility. Because they are both permissive, PostgreSQL combines them with OR; the duplicate does not appear to widen access, but it is redundant and can create avoidable policy evaluation/maintenance overhead. Preserve the self-row restriction. A future cleanup may consolidate them into one clearly named policy after a full dependency review and tested migration.

### 2. `driver_verification_documents`: distinct intended audiences

Two SELECT policies exist:
- Admins: row is visible when the caller has a matching row in `admin_users`.
- Drivers: row is visible when `driver_id = auth.uid()`.

These are different access paths and appear intentional: administrators need to review submissions; drivers need to see their own submissions. Do not merge or remove either based solely on the advisor warning. Confirm admin membership table integrity and ensure the private Storage object policy remains aligned with document ownership/review access.

### 3. `trip_reviews`: distinct review participants and administrators

Three SELECT policies exist:
- Admins: membership in `admin_users`.
- Reviewees: `reviewee_id = auth.uid()`.
- Reviewers: `reviewer_id = auth.uid()`.

These serve three distinct audiences. Removing one would hide reviews from a legitimate participant group or administrators. The OR composition is appropriate if the product intends both sides of a review to see it. Confirm the application does not expose private review metadata beyond the fields intended for those participants.

### 4. `trip_safety_reports`: reporter and administrator access

Two SELECT policies exist:
- Admins: membership in `admin_users`.
- Reporters: `reporter_id = auth.uid()`.

These serve distinct audiences. Retain both unless the safety-report privacy model is intentionally changed. In particular, the reported subject should not gain access merely because they are a trip participant; the current reporter predicate does not grant that access.

## Risk interpretation

- The advisor warning is not proof of an authorization vulnerability. Multiple permissive policies are OR-combined; each additional predicate can expand the set of rows visible to a role.
- The duplicate `admin_users` policy is the only exact redundant SELECT policy found in this four-table review.
- The remaining policies encode distinct administrator/owner/participant access requirements and should not be blindly consolidated.
- This review did not inspect every column returned by the Data API, Storage object policies, application-side filtering, or all policies on other tables. It is not a complete privacy certification.

## Safe next steps

1. Before any cleanup, obtain a verified database and Storage backup and rehearse restoration.
2. Review all reads of `admin_users` to confirm both policy names are not referenced operationally (policy names are not normally application API contracts, but migrations or tooling may refer to them).
3. Consolidate the two identical `admin_users` SELECT policies in a reviewed migration, preserving exactly the same predicate and authenticated role.
4. Keep the distinct SELECT policies on the other three tables; test as admin, driver/document owner, review author, review recipient, safety-report author, and unrelated authenticated user.
5. Re-run Supabase Security Advisor and inspect actual row results under each test identity after any future change.

**Status:** AUDIT ONLY. No policy cleanup has been applied. Production remains unchanged.
