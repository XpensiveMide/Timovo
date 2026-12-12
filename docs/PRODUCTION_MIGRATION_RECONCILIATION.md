# Production migration reconciliation — 12 December 2026

## Scope and safety

This is a read-only comparison of the TIMOVO feature branch with the live Supabase project. It is not an approval to deploy. No production schema, rows, Storage policies, Auth settings, Cloudflare settings, or migration history were changed.

Feature branch: `feature/live-driver-discovery-fair-fares`
Branch commit inspected: `c967521f60165c6ba507ec3cb55efa103098f434`
Production project: TIMOVO (Europe)
Production migration registry count: 66

## Findings confirmed in production

- `public.vehicles` exists with 13 columns and RLS enabled.
- `public.vehicle_verification_documents` exists with 11 columns and RLS enabled.
- The production schema already contains the vehicle review fields introduced by the vehicle-foundation branch migration. The vehicle-document table also exists.
- `public.driver_presence` is absent.
- The four settlement/ledger tables introduced by the branch settlement migration are absent: `timovo_trip_settlements`, `timovo_financial_journal_batches`, `timovo_financial_ledger_entries`, and `timovo_financial_reconciliation_alerts`.
- `customer_find_nearby_drivers` and `customer_get_fair_fare_guide` are absent from production.
- The two checked vehicle-administration functions `admin_review_vehicle_document` and `admin_set_driver_verification` are present.
- The checked Realtime publication does not include `driver_presence`, `vehicles`, or `vehicle_verification_documents`.
- Production migration history contains 66 versions. Four entries dated 2026-12-10 exist, but the feature branch's timestamped migration filenames are not represented as a simple one-to-one history match. Do not infer that a migration is applied or unapplied from filename similarity alone.

## Important migration hazard

The branch's `202612100001_vehicle_verification_foundation.sql` is not safe to replay verbatim against the current production database. It contains an unconditional update that resets every existing vehicle to `pending` and clears its review metadata, and it takes approved drivers offline when their vehicles are not approved. Even though the current snapshot showed no approved vehicle, this is still a destructive operational reset and must not be part of a blind replay.

That migration also creates policies and functions that are subsequently tightened by later branch migrations, including the AAL2 administrator-MFA enforcement migration. Any production release must be a reconciled, ordered release set, not a partial replay that leaves the earlier weaker authorization definitions in place.

## Release blockers

1. No separate hosted staging project is available. The two active Free-plan Supabase project slots are occupied by TIMOVO and EquipMarket. EquipMarket is not a staging target.
2. The full schema replay and eight latest automated workflows passed on the branch, but those are disposable local/CI validations; they do not establish a hosted production-safe migration.
3. Live driver discovery and fair-fare RPCs and the presence table are not installed in production.
4. The settlement/ledger tables and related financial functions are not installed in production. Provider sandbox end-to-end checkout/refund/payout validation remains outstanding.
5. The Realtime publication needs a reviewed, least-privilege update before the new presence/vehicle review experience can rely on it.
6. Existing Supabase security-advisor findings and disabled leaked-password protection remain separate launch blockers.

## Required safe next steps

- Compare each branch migration against live table columns, constraints, indexes, triggers, policies, function definitions and grants, Storage bucket settings/policies, Realtime membership, and data effects.
- Split migrations containing data resets or policy/function replacement into reviewed additive or carefully guarded changes. Preserve existing account, driver, vehicle, booking and payment data.
- Reconcile the existing vehicle foundation rather than re-running its unconditional vehicle-status reset.
- Confirm function execution grants explicitly, especially for every SECURITY DEFINER function. Keep internal financial journal functions inaccessible to browser roles; admin RPCs must retain AAL2 and admin-allow-list checks.
- Test the exact reconciled release set on a separate staging project with synthetic accounts and Paystack test credentials.
- Obtain explicit owner approval before any production migration, deployment, merge, paid-plan change, or Cloudflare configuration change.

## Latest automated validation

All eight GitHub Actions workflows passed on branch commit `c967521f60165c6ba507ec3cb55efa103098f434`: live-driver discovery/fair-fare safeguards, scheduled-booking and vehicle concurrency, AI booking safety, Paystack refund reconciliation, commission/settlement/payout checks, inline JavaScript syntax, browser smoke, and custom schema replay.

Passing automated checks do not mean production is migrated or launch-ready.
