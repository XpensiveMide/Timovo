# TIMOVO Isolated Test Execution and Recovery Runbook

**Date:** 2026-12-09  
**Target branch:** `feature/timovo-live-trip-map`  
**Status:** Operational runbook; no environment created and no tests executed.

## 1. Objective

Provide a controlled path from the current design-only state to repeatable service-specific booking tests without risking the existing TIMOVO production database, Auth users, Storage objects, payments or live site.

This runbook is paired with:
- `docs/TIMOVO-SERVICE-SPECIFIC-BOOKING-DATA-MODEL-AND-SECURE-IMPLEMENTATION-CONTRACT-2026-12-09.md`
- `docs/TIMOVO-SERVICE-SPECIFIC-BOOKING-SECURITY-AND-REGRESSION-TEST-PACKAGE-2026-12-09.md`
- `docs/TIMOVO-BACKUP-READINESS-VERIFIED-ENVIRONMENT-LIMITS-AND-RESTORE-PATH-2026-12-09.md`
- `docs/TIMOVO-RECOVERY-WORKSPACE-BACKUP-MANIFEST-AND-RESTORE-TEST-CHECKLIST-2026-12-09.md`

## 2. Hard safety rules

1. Do not apply proposed schema changes to production.
2. Do not use production credentials, real customer records, real phone numbers or identity documents as test fixtures.
3. Do not weaken `auth.uid()`, RLS, payment verification or admin checks to make tests pass.
4. Never put a Supabase service-role key, Paystack secret, JWT, password or private Storage URL in browser code, GitHub files, logs or screenshots.
5. Do not create a paid Supabase branch/project until the owner explicitly approves the quoted cost and duration.
6. Do not deploy the feature branch to the production Pages project.
7. A backup is not considered verified until a restore has been completed and checked in an isolated destination.

## 3. Environment map

| Environment | Intended use | Allowed actions |
|---|---|---|
| Production Supabase project | Existing users and live data | Read-only inspection only during this work |
| Production Pages site | Existing public site | No deployment or configuration changes |
| GitHub feature branch | Design, SQL drafts, test code and documentation | Commit reviewed source and test assets |
| Isolated Supabase project/branch | Disposable schema, synthetic users and test data | Mutations only after explicit approval |
| Preview Pages project | Browser integration against isolated backend only | Preview deployment only after environment variables are confirmed safe |

The feature branch is not itself an isolated database. A Git branch does not protect the hosted Supabase project.

## 4. Gate A — source and migration integrity

Before a database test environment is created:

- Confirm the intended GitHub branch is `feature/timovo-live-trip-map`.
- Confirm production branch remains `main`.
- Confirm the 39 reconstructed migration source files match the hosted migration ledger and review any discrepancies.
- Identify the migration owner used by the actual deployment workflow.
- Separate executable migrations from review-only proposals under `docs/proposals/`.
- Ensure no review-only SQL is accidentally included in the production migration sequence.
- Record the current commit SHA and migration list in the test run record.

**Pass condition:** reviewers can identify exactly which migration files would run, in order, and which environment they target.

## 5. Gate B — complete backup and restore evidence

Required backup coverage:

| Data class | Required recovery evidence |
|---|---|
| PostgreSQL schema and data | Database dump/export and integrity checks |
| Auth users and identity state | Supported Auth export or documented recovery method |
| Storage metadata | Bucket/object metadata export |
| Storage object bytes | Actual object copies, not only metadata |
| Edge Functions | Source, configuration names and deployment inventory |
| Secrets | Secure owner-controlled inventory of names and rotation/re-entry plan; never commit secret values |
| GitHub source | Branch, commit SHA and migration source snapshot |
| Cloudflare Pages | Project settings, branch mapping and environment-variable names; never export secret values into Git |

A SQL dump alone is not a complete backup of Auth, Storage object bytes, Edge Functions, provider secrets or Cloudflare configuration.

Required restore drill:
1. Restore schema and data into a disposable destination.
2. Confirm expected tables, constraints, functions, triggers, policies and migration ledger.
3. Confirm synthetic Auth login works in the restored environment.
4. Confirm Storage metadata and representative object bytes are recoverable.
5. Confirm Edge Function source and configuration can be redeployed without exposing secrets.
6. Run smoke checks for booking read, booking creation, driver offer, cancellation and payment test-mode flow.
7. Record evidence and any missing recovery elements.

**Pass condition:** a second operator can restore the environment from the documented backup without accessing production data or relying on undocumented steps.

If restore cannot be performed, stop. Do not treat an export file or Dropbox folder as proof of recoverability.

## 6. Gate C — isolated environment approval

Before provisioning:
- Show the exact Supabase product, region, expected duration and current quoted price.
- The previously observed development-branch estimate was US$0.01344/hour; verify the current quote in the account before any decision.
- State that the estimate may change and that usage continues to incur cost while the resource exists.
- Obtain explicit owner approval for creation and for any later extension.
- Confirm the isolated environment has no production customer data and no production payment keys.
- Use Paystack test credentials only if payment integration is specifically in scope.
- Ensure the isolated environment's URL and anon key are used only by the preview app.
- Keep service-role keys only in server-side secret storage.

**Pass condition:** explicit approval and a recorded environment identifier, cost estimate, expiry/cleanup owner and access list.

No environment is to be created by this runbook.

## 7. Gate D — isolated schema and test-data setup

1. Apply reviewed migrations to the isolated database in recorded order.
2. Apply the service-specific details migration only after independent SQL review.
3. Verify RLS is enabled and all policies are present.
4. Verify grants separately from RLS policies.
5. Create disposable test identities: Customer A/B, Driver A/B, Assigned Driver, Admin A, non-admin and anonymous.
6. Seed synthetic service cities and service eligibility.
7. Create only synthetic bookings and detail records.
8. Record fixture identifiers in a private test run record, not in public repository docs.
9. Verify cleanup can remove fixtures without deleting audit evidence needed for tests.

Do not copy production users or documents into the test environment.

## 8. Gate E — execution order

Run tests in this order; stop on first release-blocking failure.

| Order | Test group | Exit condition |
|---:|---|---|
| 1 | Migration/schema validation | Constraints, indexes, functions and triggers match approved design |
| 2 | Grants and RLS | Cross-user and anonymous access denied |
| 3 | Service validation | Correct service-specific fields accepted; invalid combinations rejected |
| 4 | Atomicity | No parent-only or child-only booking after failure |
| 5 | Idempotency/concurrency | Retries do not duplicate; only one driver assignment wins |
| 6 | Privacy | Recipient details and sensitive fields disclosed only at authorized stage |
| 7 | Existing booking regression | Current ride and driver-fare workflow remains functional |
| 8 | Payments and trip lifecycle | Checkout, webhook, cancellation and status transitions remain valid |
| 9 | Browser preview | Mobile layout, validation, session handling and error states behave correctly |
| 10 | Restore rehearsal | Test environment can be rebuilt from the recorded recovery package |

For every test, capture expected result, actual result, pass/fail, role context, sanitized error and evidence link.

## 9. Gate F — preview-only integration

- Create a preview deployment only after the preview project is confirmed to point at the isolated Supabase URL.
- Verify preview environment variables are not inherited from production.
- Confirm no production Paystack key, webhook secret or service-role key is present.
- Run tests on an iPhone-sized viewport and at least one desktop viewport.
- Verify browser refresh, back navigation, expired session, duplicate tap, slow connection and offline shell behaviour.
- Confirm offline UI never claims that a booking, payment or dispatch has succeeded.
- Do not enable live SMS, USSD, push, video or paid routing services during this stage.

**Pass condition:** preview tests use only isolated synthetic data and no live provider charges or real passenger dispatch.

## 10. Gate G — release decision

A release recommendation requires:
- Verified backup and restore drill.
- Reviewed migration diff and rollback plan.
- All security and regression tests passing.
- No unresolved critical/high-severity access-control or privacy issue.
- Payment and webhook tests passing in provider test mode.
- Product copy accurately describes capabilities and limitations.
- Operational support, incident response and city activation are ready.
- Explicit owner approval for production release.

A passing preview does not itself authorize production deployment.

## 11. Phone-only working procedure

The owner currently works from an iPhone without a computer. Therefore:

- Keep source changes and review artifacts in the GitHub feature branch.
- Do not ask the owner to run terminal commands, install a CLI or paste SQL into the production SQL editor.
- Use the GitHub mobile web interface for reviewing documents and commits.
- Use the Supabase dashboard only for read-only inspection until a safe isolated environment is approved.
- If a step genuinely requires a desktop CLI or local restore, mark it as blocked and preserve the exact command/runbook for later use on the owner's own computer.
- Never substitute an unsafe production edit merely because the owner is using a phone.

## 12. Current status and next executable work

| Work item | Status |
|---|---|
| Booking data-model contract | Prepared on feature branch |
| Security/regression test package | Prepared on feature branch |
| Migration source recovery | Reconstructed; integrity review recorded |
| Complete backup | Not yet proven complete |
| Restore drill | Not performed |
| Isolated Supabase environment | Not created; explicit cost approval required |
| Service-detail migration | Not implemented/applied |
| Automated test execution | Not performed |
| Preview integration | Not performed |
| Production changes | None in this workstream |

**Next safe engineering task:** review the service-detail migration design against the recovered migration history and current database objects, then prepare a migration-only review package with forward SQL, rollback SQL and read-only verification SQL. Keep it outside `supabase/migrations/` until the isolated environment and backup gates pass.

## 13. Completion record template

For each future run, fill in:

- Run ID:
- Branch and commit:
- Isolated project identifier:
- Approved cost and expiry:
- Backup artifact references:
- Restore drill result:
- Migration versions:
- Test IDs passed:
- Test IDs failed:
- Open security findings:
- Preview deployment:
- Cleanup completed:
- Reviewer:
- Owner release decision:

Do not fill this record with assumed or simulated results.
