# TIMOVO priorities 1–8 implementation status

## 1. Schema replay
The latest disposable full-schema replay passed on 2026-12-23 against `main` commit `ef4b88137b64eb601db868d899c18b93386175b5` (GitHub Actions run 51284265240). All replay steps passed: schema-only baseline restore, feature migration replay, single-active-session validation, expected-object checks, passenger vehicle approval, evidence-based no-show disputes and RLS/RPC permissions, driver location privacy, final driver-set fare permissions and invariants, local Auth/TOTP MFA/private Storage tests, and advanced-platform privacy/default-off checks. This validates replay in a disposable environment only; it is not a separate hosted restore.

## 2. Hosted restore
Still a hard production gate. No second hosted Supabase project has been provisioned and restored. Do not run production migrations or enable feature flags until a separate hosted project is available, a schema+Auth+private Storage restore is verified, and a documented recovery test passes. Keep the production backup-approval gate disabled. Do not copy production user data into an unapproved environment.

## 3. Advanced trip safety
Added a private, service-role-only signal store for unexpected stops, route deviations, stale locations and duration outliers. Route deviation must be computed against an actual trusted route. Signals do not automatically contact emergency services, cancel trips, or penalise users. Existing SOS/trusted-contact sharing remains separate.

## 4. Demand heatmaps
Added coarse cell aggregates only, with a minimum count of five. No exact coordinates, booking IDs, passenger or driver identifiers are exposed. A trusted aggregation job and driver-facing read RPC are still required before activation.

## 5. Driver incentives
Added campaign and ledger foundations with explicit prefunding, budget caps, idempotency and auditable statuses. No incentive is promised or paid until funds are reconciled and settlement controls are verified.

## 6. Women-for-women matching
Added private, explicit opt-in records. Driver eligibility is self-attested with recorded consent; no gender is inferred from names, photos or documents. Matching remains off until UX, verification, abuse reporting, cancellation fairness and local legal review are complete.

## 7. Parcel expansion
Added private multi-stop manifest foundations (up to ten stops) while preserving the existing single-recipient parcel flow. Per-stop delivery proof, route optimization, recipient notification, failed-stop handling and claims reconciliation need dedicated RPC/UI and tests.

## 8. Intercity fares
Existing intercity booking destination foundation remains in place. Added itemized NGN fare quote storage with computed totals and expiry. This does not activate dispatch or imply origin/destination licensing, insurance, route approval or driver coverage.

## Release rule
All six new feature gates are seeded OFF and constrained OFF. Browser roles have no direct access to the new private tables. Production migrations remain blocked until the hosted restore requirement is met. No production data, active bookings, user accounts, or existing features are altered by this repository-only change.
