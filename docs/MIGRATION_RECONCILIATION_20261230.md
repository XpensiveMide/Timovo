# TIMOVO migration reconciliation — 30 December 2026

## Scope and method

This is a read-only inventory of the connected TIMOVO Supabase project and the development branch `product/complete-workspace-structure`. It records migration metadata only; it does not inspect customer rows or change database state.

Project reference: `xgtqeoeuxlvqwyqyolki`.

## Production migration registry

- Production Supabase reports **310 applied migration records**.
- The latest recorded production migration is `20261223065554 improve_scheduled_reminder_reliability`.
- The repository development branch contains **246 SQL migration files**.
- Migration filenames and the production registry's generated version identifiers are not consistently identical. A raw timestamp-only comparison is therefore invalid. Earlier migrations must be reconciled by exact migration name and documented equivalence, not by filename timestamp alone.

## Late development migrations not found in the production registry

A comparison of normalized migration names found **39 development-branch migrations dated 28–31 December 2026** with no matching name in the production registry. These include controls for:

- Per-market operational readiness and service-specific approvals.
- Compliance evidence expiry and write-time validation.
- Active-session and MFA requirements for financial direct reads.
- Payout recipient, payout transfer, refund and claim concurrency protections.
- Driver document eligibility, service-area compliance and driver online/discovery/offer gates.
- Motorcycle parcel booking and rider revalidation.
- Stale driver presence cleanup and trip-share quota serialization.

The exact filenames are present in `supabase/migrations/` on the development branch. The absence of these names in the production migration registry is a migration-history finding; it is **not**, by itself, proof that every associated schema effect is absent or that the files can safely be applied without dependency analysis.

## Staging availability

The Supabase project branch inventory returned only the default `main` branch. No separate development/staging database branch was present at the time of this check. No staging branch or project was created, because provisioning can incur charges and requires a deliberate cost decision.

## Expanded exact-name reconciliation (30 December 2026)

A fresh read-only comparison was run against the production Supabase migration registry and the recursive development-branch Git tree. It found 310 production migration records and 246 SQL migration files in the development branch. After normalizing migration names (removing numeric prefixes and the `.sql` suffix), 191 branch files have an exact name match in the production registry and 55 do not. The 55 comprise the 39 late-December files listed above plus 16 earlier files:

- `202612100009_nationwide_university_town_recruitment.sql`
- `202612100013_admin_mfa_aal2_enforcement.sql`
- `202612100015_serialize_vehicle_detail_edits.sql`
- `20261214015500_clear_driver_presence_when_unavailable.sql`
- `20261214140000_enforce_one_active_trip_per_driver.sql`
- `20261214140000_restrict_internal_verification_helpers.sql`
- `20261214141000_withdraw_offers_when_driver_unavailable.sql`
- `20261214150000_exclude_busy_drivers_from_nearby_matching.sql`
- `20261215084000_align_driver_fare_offer_identity_with_registered_driver.sql`
- `20261215150000_add_booking_pickup_coordinates.sql`
- `20261215180000_validate_trip_chat_message_length.sql`
- `20261223112000_allow_cleanup_of_unrecorded_parcel_evidence.sql`
- `20261223150000_passenger_vehicle_approval_gate.sql`
- `20261223160000_evidence_based_trip_no_show_disputes.sql`
- `20261223170000_advanced_platform_foundations.sql`
- `20261223180000_optimize_auth_rls_initplans.sql`

This is an exact normalized-name comparison, not a schema-diff result and not proof that all 55 effects are absent from production. Some entries may be represented by differently named production migrations, merged migrations, or later corrective migrations. Each must be resolved by comparing SQL effects and current catalog definitions before any replay decision. The earlier 39-file figure was only the late-December subset, not the full unmatched set.

## Schema-replay workflow scope finding

Inspection of `.github/workflows/full-schema-replay.yml` confirms that the workflow does not automatically replay all branch migrations. After restoring the live schema-only baseline, it applies a manually curated list of 20 feature migration files, then applies three single-active-session migrations. It then runs targeted schema, RLS, Auth/Storage and feature-contract checks. The workflow does not enumerate all branch migration files, compare them with the source `supabase_migrations.schema_migrations` registry, or apply every migration absent from that registry. Therefore, even a successful run of this workflow would validate only its selected replay set and targeted assertions—not the full development-branch migration chain. The 39 late-December migration files identified above are not included in its explicit replay list.

## CI evidence correction

The pull-request history for commit `6a6686e32c8142e148567fb3a1bc41f498834e31` contains 24 successful PR workflows and no full schema-replay workflow. The latest verified PR commit `12056d127de15cdd0a0f296cb3d2f9cb0e190a51` contains 25 successful PR workflows, also without a full schema-replay workflow.

An earlier PR description claimed a complete Supabase schema replay passed on the former commit. That claim was unsupported by the recorded PR workflow history and has been corrected in the PR description.

## Required next steps

1. Produce a reviewed schema-only baseline of the existing application schema, including tables, constraints, indexes, functions, triggers, grants, RLS policies, Storage bucket metadata and Storage policies. Exclude all production rows and secrets.
2. Reconcile all 246 branch migration files against the 310 production registry entries using exact names, known historical aliases and schema effects. Resolve the 39 late branch-only migration records explicitly.
3. Provision an isolated Supabase test environment only after its cost and owner are clear. Do not use production or another project as staging.
4. Apply the reviewed baseline and the intended migration sequence in that isolated environment; test Auth, Storage, RLS, MFA/session cases, workflows and concurrency using synthetic accounts and records.
5. Record the exact tested commit, migration output, schema diff and test results before closing this release blocker.

## Safety boundary

- No production SQL, migration, policy, function, Auth setting, Storage object, payment or payout was changed by this inventory.
- Do not apply the 39 late migrations to production as an experiment.
- No PR merge or Cloudflare production deployment is authorised by this document.
- TIMOVO remains unverified for public launch until the integrated migration and operational gates pass.
