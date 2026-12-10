# TIMOVO administrator MFA rollout and test gate

Status: implementation prepared on `feat/vehicle-verification-foundation`; not applied to production and not yet runtime-tested.

## What the branch now contains

- The Admin Dashboard detects the Supabase Auth assurance level.
- An admin session at `aal1` is kept out of the admin data panels.
- An admin without a verified TOTP factor is offered authenticator enrolment with a QR code and manual setup key.
- An admin with a verified factor is prompted for a six-digit challenge code.
- If a prior setup was interrupted, the admin can discard the unverified factor and restart enrolment from the dashboard.
- The browser clears the displayed setup key and QR after successful verification.
- Migration `202612100013_admin_mfa_aal2_enforcement.sql` defines `public.is_admin_aal2()`, requiring both a matching `admin_users` row and JWT `aal2`.
- The helper is applied to admin RLS policies, privileged SECURITY DEFINER RPCs, driver/vehicle review triggers, and admin access to private driver/vehicle document storage.

## Protected paths included

- Driver recruitment follow-up read/insert.
- Driver verification document review and administrator-wide read.
- Driver records: administrator-wide read/update; each driver retains their own access.
- Trip review and safety report administrator reads.
- Vehicle document and vehicle administrator reads.
- Private driver-document and vehicle-document object reads.
- Driver identity/licence review trigger.
- Vehicle and vehicle-document review-field triggers.
- Driver recruitment contact lookup.
- Driver verification approval.
- Service-area activation/deactivation.
- Safety-report review.
- Vehicle approval and vehicle-document review.

The migration intentionally does not change passenger/driver self-service policies or public service-area reads.

## Mandatory release order

1. Create an isolated TIMOVO staging project or a verified disposable database branch. Do not use EquipMarket as staging.
2. Apply all prerequisite branch migrations to staging in timestamp order, including vehicle verification, expiry enforcement, serialized driver-document review, and storage restrictions.
3. Deploy the branch application to a staging URL connected only to staging Auth and database.
4. Enrol a dedicated test administrator in TOTP. Also test interrupted enrolment, restart/removal of an unverified factor, and recovery after losing an authenticator. Keep a separate recovery administrator available before enforcing MFA.
5. Apply migration `202612100013_admin_mfa_aal2_enforcement.sql` to staging.
6. Run every test below using separate passenger, driver, non-admin, and admin identities.
7. Confirm recovery and factor replacement procedures.
8. Only then request explicit approval for production migration and deployment.

Do not apply this migration to the current live database before the application rollout is ready. Once applied, an admin at `aal1` will intentionally lose privileged access until they complete TOTP verification.

## Required negative and positive tests

| Identity/session | Expected result |
|---|---|
| Anonymous | Cannot read admin records, private documents, or invoke admin RPCs |
| Authenticated non-admin at aal1 | Cannot read admin records, private documents, or invoke admin RPCs |
| Admin at aal1 | Can see the MFA challenge only; admin dashboard data and all admin RPCs are denied |
| Admin at aal2 | Can read permitted admin data and perform permitted admin actions |
| Driver at aal2 but not in admin_users | Still denied admin actions |
| Driver at aal1 | Can retain only their own permitted driver/document access |
| Passenger at aal1 | Passenger booking and trip access remains unchanged |

Exercise all admin RPCs: recruitment contact, driver approval, service-area activation, safety-report review, vehicle approval, and vehicle-document review. Confirm invalid/expired evidence rules still work.

Driver/vehicle separation and active-trip regression tests:
- With approved identity and a current approved driver's licence, approve a driver who has no registered vehicle. The RPC must succeed, leave the driver offline, and must not approve any vehicle.
- Attempt to set that driver online without an approved vehicle and current vehicle documents. The availability RPC must reject the request.
- Register a vehicle and complete its independent document review; only then may the driver pass the vehicle readiness gate.
- Assign a driver to an accepted, arrived, or in-progress trip and attempt to reject the driver. The admin RPC must reject the decision and leave the driver unchanged.
- Confirm the same rejection is permitted after the active trip has ended, subject to the other admin checks.


Exercise storage: a driver can read their own permitted private files; another driver cannot; an aal1 admin cannot; an aal2 admin can.

Vehicle evidence immutability regression tests:
- As a driver, attempt to update an uploaded vehicle document's `object_path`, `document_type`, `vehicle_id`, `driver_id`, or `valid_until`. Every attempt must be rejected.
- As an aal1 administrator, attempt to change a review decision or any evidence metadata. Every attempt must be rejected.
- As an aal2 administrator, approve/reject a document using only review fields (`review_status`, `review_note`, `reviewed_at`, `reviewed_by`). The decision may succeed, but changing evidence ownership, type, file path or expiry must still be rejected.
- As an aal2 administrator, attempt an update with `review_status = NULL` and valid reviewer metadata. The trigger must reject it; only `approved` or `rejected` is valid.
- Verify insurance and roadworthiness uploads require a future Nigeria-local expiry date; expired evidence and evidence missing a required expiry date cannot be approved.
- Upload a replacement document rather than editing an existing document's evidence or expiry metadata.

Exercise RLS: test each policy listed in the migration with aal1 and aal2 tokens, including both SELECT and UPDATE/INSERT paths where applicable.

## Static migration review queries

Run these only in staging after applying the migration:

```sql
select public.is_admin_aal2();

select tablename, policyname, cmd, qual, with_check
from pg_policies
where schemaname in ('public','storage')
  and (
    coalesce(qual,'') ilike '%is_admin_aal2%'
    or coalesce(with_check,'') ilike '%is_admin_aal2%'
  )
order by schemaname, tablename, policyname;

select p.proname, pg_get_functiondef(p.oid)
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'admin_get_driver_recruitment_contact',
    'admin_review_trip_safety_report',
    'admin_set_driver_verification',
    'admin_set_service_city_active',
    'admin_review_vehicle',
    'admin_review_vehicle_document'
  )
order by p.proname;
```

The static queries are not a substitute for the aal1/aal2 runtime tests.

## Focused vehicle-document review fixture

A separate PostgreSQL 17 fixture now exercises the exact `guard_vehicle_document_review_fields()` trigger function and `admin_review_vehicle_document(uuid,text,text)` RPC body from migration `202612100013_admin_mfa_aal2_enforcement.sql`:

- An allow-listed administrator at aal1 is denied.
- A non-admin claiming aal2 is denied.
- An aal2 administrator can approve current insurance evidence.
- Uploaded object path, vehicle, driver, document type and expiry cannot be changed, even by an aal2 administrator.
- NULL review status is rejected.
- Expired roadworthiness/registration and insurance missing its mandatory expiry are rejected; registration without an expiry remains permitted by current policy.
- Rejecting a mandatory vehicle document during an active trip is blocked and leaves the existing review state unchanged.

Fixture files:
- `supabase/tests/vehicle_document_review_setup.sql`
- `supabase/tests/vehicle_document_review_test.sql`
- `.github/workflows/vehicle-document-review.yml`

CI:
- Push run [48622304123](https://github.com/XpensiveMide/Timovo/actions/runs/48622304123): passed.
- Pull-request run [48622318921](https://github.com/XpensiveMide/Timovo/actions/runs/48622318921): passed.

Scope limitation: this is a focused minimal PostgreSQL schema with a test `is_admin_aal2()` helper and the exact two function bodies, not the complete migration chain, actual Supabase JWT verification, Storage, RLS policies, or real document upload path. The full isolated staging matrix remains mandatory.

## Current blockers

- TIMOVO has no isolated staging database available on the current plan.
- The current Cloudflare Pages preview intentionally disables authentication and writes because it points at the live Supabase project.
- The new TOTP UI cannot be safely runtime-tested against production.
- No production migration, PR merge, production deployment, plan upgrade, or account change has been performed.

Until the full staging matrix passes, the Security Centre must continue to state that project-admin MFA is prepared in the development branch, not active in production.


## Driver-document NULL review decision regression

Static review found that the driver-document review trigger used
`review_status NOT IN ('approved','rejected')` without an explicit NULL
check. Because SQL evaluates that expression as unknown for NULL, the trigger
must fail closed independently of its RPC and RLS protections.

Both branch definitions now explicitly reject NULL:
- `202612100011_serialize_driver_document_review.sql`
- `202612100013_admin_mfa_aal2_enforcement.sql`

The CI guard `supabase/tests/check_driver_document_null_guard.py` checks both
definitions and runs in the scheduled-booking workflow before the concurrency
fixture. Push run [48627216757](https://github.com/XpensiveMide/Timovo/actions/runs/48627216757)
and pull-request run [48627231281](https://github.com/XpensiveMide/Timovo/actions/runs/48627231281)
both passed. The first workflow attempt failed because the checker regex was
over-escaped; the checker was corrected and the successful runs above include
the fixed script. This is a source-level regression guard, not a replacement
for the full trigger/RLS runtime test in isolated Supabase staging.


### Driver-document review trigger runtime fixture (10 Dec 2026)

The focused PostgreSQL 17 vehicle-document review fixture now also exercises
the branch's driver identity/licence review trigger. It checks that NULL
review decisions are rejected by the trigger, a current licence can be
approved by an aal2 admin, and rejecting identity/licence during an active
trip is blocked. A parity checker compares the fixture trigger body with the
actual function in migration 202612100013.

- Push run [48627712783](https://github.com/XpensiveMide/Timovo/actions/runs/48627712783): passed fixture parity and all vehicle/driver document review assertions.
- Pull-request run [48627729714](https://github.com/XpensiveMide/Timovo/actions/runs/48627729714): passed fixture parity and all vehicle/driver document review assertions.

This is still a focused fixture with a simulated auth.uid() / JWT assurance
helper and minimal schema. It does not apply the complete migration chain or
exercise real Supabase Auth, RLS, Storage or actual uploads.
