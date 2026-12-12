# Production migration reconciliation — 12 December 2026

## Scope and safety

This is a read-only comparison of the TIMOVO feature branch with the live Supabase project. It is not an approval to deploy. No production schema, rows, Storage policies, Auth settings, Cloudflare settings, or migration history were changed.

Feature branch: `feature/live-driver-discovery-fair-fares`
Production project: TIMOVO (Europe)
Production migration registry count: 66

## Findings confirmed in production

- `public.vehicles` exists with 13 columns and RLS enabled.
- `public.vehicle_verification_documents` exists with 11 columns and RLS enabled.
- The production schema already contains the vehicle review fields and review functions.
- `public.driver_presence` is absent.
- The four settlement/ledger tables introduced by the branch settlement migration are absent: `timovo_trip_settlements`, `timovo_financial_journal_batches`, `timovo_financial_ledger_entries`, and `timovo_financial_reconciliation_alerts`.
- `customer_find_nearby_drivers` and `customer_get_fair_fare_guide` are absent from production.
- The checked Realtime publication does not include `driver_presence`, `vehicles`, or `vehicle_verification_documents`.
- Production migration history contains 66 versions. Branch migration filenames do not map one-to-one to production history. Do not infer migration status from filename similarity.

## Vehicle verification review

- The existing `guard_vehicle_review_fields()` trigger forces newly inserted vehicles to pending and prevents non-admin changes to verification status/review metadata. It also blocks vehicle identity changes during active trips, resets verification after identity changes, and takes the driver offline.
- Authenticated currently has SELECT on `vehicles`, but no table-level UPDATE grant. This is an important additional protection; the owner-scoped UPDATE policy alone does not grant update access.
- `admin_review_vehicle()`, `admin_review_vehicle_document()`, and `admin_set_driver_verification()` require the admin MFA helper and allow-list check. Vehicle approval checks required identity fields and current documents; driver approval checks approved identity and current licence.
- Vehicle-document review serializes on driver/vehicle rows and rejects expired safety documents. Rejecting required safety documents invalidates vehicle approval and takes an approved driver offline.
- The existing vehicle review foundation therefore must be preserved and reconciled, not replayed or replaced casually.

## Driver-discovery dependency review

A read-only inspection of the existing production helper functions confirms that the staged discovery flow reuses established driver/vehicle eligibility checks rather than inventing a separate approval path:

- `driver_has_current_license(uuid)` requires an approved driver's-licence document whose validity reaches the current Africa/Lagos date. Its EXECUTE ACL is limited to `postgres` and `service_role`; it is called inside privileged server-side functions.
- `vehicle_has_current_documents(uuid)` requires approved, current vehicle-registration and insurance documents. If a roadworthiness document exists, it must also be approved and current. Its EXECUTE ACL is limited to `postgres` and `service_role`.
- `driver_set_availability(boolean)` is executable by authenticated users and enforces approved driver status, current licence, no active trip, an active Nigerian operating town, an approved vehicle with current documents, and an allowed vehicle arrangement before taking a driver online. The function is SECURITY DEFINER with a restricted `pg_catalog` search path.
- The staged nearby-driver RPC calls the two restricted helper functions from its SECURITY DEFINER context. The passenger-facing function returns approximate coordinates rounded to three decimal places, distance and basic vehicle/driver display fields; it does not return stable driver IDs, phone numbers or number plates.

This read-only dependency review supports the branch's intended eligibility model, but it does not install the discovery objects in production or replace end-to-end staging tests.

## Important migration hazard

The branch's `202612100001_vehicle_verification_foundation.sql` is not safe to replay verbatim against the current production database. It contains an unconditional update that resets every existing vehicle to `pending` and clears its review metadata, and it takes approved drivers offline when their vehicles are not approved. This is a destructive operational reset and must not be part of a blind replay.

That migration also creates policies and functions that are subsequently tightened by later branch migrations, including AAL2 administrator-MFA enforcement. Any production release must be a reconciled, ordered release set, not a partial replay that leaves weaker authorization definitions in place.

## Additional table-privilege hardening finding

A read-only grant audit found that the `authenticated` database role has table-level `TRUNCATE`, `TRIGGER`, and `REFERENCES` privileges on several public tables, including `driver_locations`, `driver_verification_documents`, `notifications`, `timovo_privacy_requests`, `trip_messages`, `trip_reviews`, `trip_safety_reports`, and `vehicle_verification_documents`. It also has table-level `DELETE` on some of those tables.

- Row-level policies inspected restrict ordinary DELETE operations to a driver's own location rows; privacy-request delete has no matching authenticated policy; reviews and safety reports have no authenticated DELETE policy.
- RLS does not protect against TRUNCATE. However, this audit did not demonstrate that these grants are exploitable through the normal PostgREST client API. Treat them as excess database privileges requiring a controlled role/grant review, not as proof of an active remote exploit.
- Do not revoke grants blindly. First inspect Supabase default privileges, direct database access paths, table ownership, API exposure, and dependencies. Then test a least-privilege grant set on staging and confirm application workflows before considering production changes.

## Default-privilege finding

The live `pg_default_acl` catalog contains broad default grants for objects created in the `public` schema by both `supabase_admin` and `postgres`. For tables, the recorded defaults include table privileges for `anon`, `authenticated`, and `service_role`; for functions, defaults include EXECUTE for those roles. This is a separate prospective risk: newly created objects by those owner roles may inherit broad grants unless the creating migration explicitly narrows them.

- This catalog observation does not prove that every future object is exposed or that all current objects inherited these defaults; object owner and creation role matter.
- Before any new production table or function is added, the release migration should explicitly set object-level grants and, where supported and appropriate, tighten default privileges for the actual creating owner role.
- Do not issue a blanket `ALTER DEFAULT PRIVILEGES` or mass revoke in production. First identify which migration role creates objects, review Supabase-managed defaults and platform dependencies, and test the intended ACLs on staging.

## Release blockers

1. No separate hosted staging project is available. The two active Free-plan Supabase project slots are occupied by TIMOVO and EquipMarket. EquipMarket is not a staging target.
2. Local schema replay and automated workflows do not establish a hosted production-safe migration.
3. Driver discovery/fair-fare RPCs and presence table are not installed in production.
4. Settlement/ledger tables and related financial functions are not installed in production. Provider sandbox end-to-end checkout/refund/payout validation remains outstanding.
5. Realtime publication needs a reviewed least-privilege update.
6. Existing Supabase security-advisor findings and disabled leaked-password protection remain separate launch blockers.
7. Table-level grant and default-privilege hardening needs staging validation before any production change.

## Required safe next steps

- Compare every migration against live columns, constraints, indexes, triggers, policies, function definitions and grants, Storage bucket settings/policies, Realtime membership, and data effects.
- Split migrations containing data resets or policy/function replacement into reviewed additive or carefully guarded changes. Preserve existing account, driver, vehicle, booking and payment data.
- Reconcile existing vehicle foundation rather than re-running its unconditional status reset.
- Identify migration execution role and review Supabase default privileges; explicitly set grants on every new table/function and test a least-privilege role set on staging.
- Keep internal financial journal functions inaccessible to browser roles; admin RPCs must retain AAL2 and admin-allow-list checks.
- Test the exact reconciled release set on a separate staging project with synthetic accounts and Paystack test credentials.
- Obtain explicit owner approval before any production migration, deployment, merge, paid-plan change, or Cloudflare configuration change.

## Automated validation — latest code-bearing commit

Code-bearing commit tested: `0f719ebdbb0edb0d46d987563b70faaabf1fe9e5`.

All eight distinct automated workflows completed successfully on this commit, including the final custom schema replay:

- Inline JavaScript syntax.
- Mobile browser smoke.
- Driver discovery and fair-fare safeguards.
- Scheduled booking and vehicle concurrency fixtures.
- AI booking safety.
- Paystack refund reconciliation SQL tests.
- Commission, settlement and payout checks.
- Custom schema replay.

The custom schema replay (GitHub Actions run `48984474741`) completed successfully using a schema-only dump from the read-only production source, a disposable local Supabase stack, and isolated synthetic driver-discovery fixtures. It restored the baseline, replayed the listed feature migrations locally, verified expected database objects, tested local Auth/TOTP MFA/private Storage access, and tested nearby-driver eligibility, location privacy and fair-fare thresholds.

These checks validate the tested branch logic in an automated local environment. They do not prove hosted staging, real-device passenger-to-driver journeys, live GPS dispatch, Paystack sandbox checkout/webhooks, real settlement/transfer behavior, or production migration safety. Passing automated checks do not mean production is migrated or launch-ready.


## Validation refresh — 12 December 2026, latest branch head

This section supersedes the older automated-validation commit and run references above.

- Exact branch head validated: `29b276f5e0310b10ebb7fb7dcc0f4727cc5d5c81`.
- All eight automated workflows passed on this exact head: inline JavaScript syntax, mobile browser smoke, driver discovery/fair-fare safeguards, scheduled-booking and vehicle concurrency, AI booking safety, Paystack refund reconciliation, commission/settlement/payout checks, and full disposable schema replay.
- Full schema replay run: `48990856760`. It captured the live production schema and Storage configuration read-only, restored a schema-only baseline into a disposable local Supabase stack, replayed only branch migrations missing from that baseline, verified expected feature objects, tested local Auth/TOTP MFA/private Storage, and ran isolated driver-discovery/fair-fare eligibility, privacy and threshold checks. Every step completed successfully.
- Paystack refund reconciliation run: `48990860728`. Isolated PostgreSQL tests for idempotency, event ordering, amount bounds and permissions passed, as did webhook signature/helper tests.
- The live migration registry was re-read and still contains 66 entries. Its newest recorded version is `20261211204449` (`timovo_signup_consent_foundation`). The branch's seven migrations dated 12 December (`20261212000100` through `20261212000700`) are not recorded as applied in production. This is a registry observation only; it is not a migration approval.
- The safety-triage migration is included in the successful disposable replay. It adds priority, administrator assignment, acknowledgement/first-response/closure timestamps and an MFA-protected triage RPC. It remains unapplied in production.
- The duplicate SQL tail in `20261212000600_trip_safety_foundation.sql` was removed in commit `29b276f5`; the corrected migration chain then passed the full replay.
- PR #5 remains draft, open and unmerged. Production remains on `main` at `48c3d1a025b131b1b131ebc792dd3c69b4462e8f`.

The successful local replay does not remove the release blockers listed above. No production schema, data, migration history, Storage policy, Auth setting, Realtime publication, Cloudflare setting, payment configuration or deployment was changed.

## Validation refresh — 12 December 2026, documentation follow-up head

- Exact branch head: `5be13a5521831a47a3cf824c483e9c2903d77df5`.
- All seven automated workflows triggered by this documentation follow-up completed successfully: inline JavaScript syntax, mobile browser smoke, driver discovery/fair-fare safeguards, scheduled-booking and vehicle concurrency, AI booking safety, Paystack refund reconciliation, and commission/settlement/payout checks.
- Full disposable schema replay run `48992080692` completed successfully. The read-only production schema and Storage configuration were captured; the schema-only baseline was restored into a disposable local Supabase stack; feature migrations absent from the baseline were replayed; expected objects were verified; local Auth/TOTP MFA/private Storage and isolated driver-discovery/fair-fare tests all passed; and cleanup completed.
- PR #5 remains draft, open and unmerged. Production remains on `main` at `48c3d1a025b131b1b131ebc792dd3c69b4462e8f`.
- This is local automated validation only. Hosted staging, real-device passenger-to-driver testing, live GPS dispatch, Paystack sandbox checkout/webhooks and settlement/transfer verification remain release gates. No production migration, data, settings, deployment or payment configuration was changed.
