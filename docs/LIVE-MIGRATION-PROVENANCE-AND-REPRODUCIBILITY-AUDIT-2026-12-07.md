# TIMOVO — live database migration provenance and release reproducibility audit

**Date:** 7 December 2026  
**Project:** Timovo (`xgtqeoeuxlvqwyqyolki`, eu-west-1)  
**Status:** Read-only inventory and release gate; no migrations or settings changed

## Executive summary

The live Supabase database reports 39 migration-history entries, ending with `20261207121935_add_fare_snapshot_and_secure_payment_attempt_foundation`. The repository's previously inspected structure did not contain a complete checked-in `supabase/migrations/` directory matching this live history; it contained draft SQL and design documents. This is a release-critical reproducibility gap.

A migration-history row is not the same as having the exact migration SQL in version control. Do not attempt to reconstruct missing migration files from migration names, current schema, or draft documents and then apply them to production. First recover the authoritative SQL from the original development environment, source-control history, backups or Supabase migration artifacts, then verify it against the live schema.

## Verified live project state

- Supabase project is `ACTIVE_HEALTHY`.
- PostgreSQL engine version reported: 17.12.0.000.
- Region: `eu-west-1`.
- Live migration history contains 39 entries.
- Latest recorded migration: `20261207121935_add_fare_snapshot_and_secure_payment_attempt_foundation`.
- The migration history includes foundational dispatch, driver verification, safety reporting, ratings, profile, messaging, location, role protection and payment-attempt work.
- No migration was applied during this audit.

## Migration history inventory

The live migration history returned these 39 entries:

1. `20261206080843_restrict_internal_trigger_function_execution`
2. `20261206080852_allow_approved_available_drivers_to_view_pending_bookings`
3. `20261206080953_secure_driver_offer_acceptance`
4. `20261206081014_correct_customer_acceptance_of_driver_offers`
5. `20261206081056_protect_driver_verification_and_availability_fields`
6. `20261206081117_prevent_duplicate_driver_offers_and_add_safe_availability_control`
7. `20261206081124_permit_only_validated_driver_availability_rpc`
8. `20261206081233_allow_offer_acceptance_to_reserve_driver`
9. `20261206081251_remove_duplicate_driver_offer_index`
10. `20261206081307_clear_stale_offers_after_driver_assignment`
11. `20261206081416_add_timovo_booking_and_dispatch_indexes`
12. `20261206192103_remove_duplicate_offer_index_add_booking_driver_index`
13. `20261207085410_optimize_timovo_rls_policies`
14. `20261207085444_tighten_driver_table_grants`
15. `20261207085458_apply_least_privilege_public_table_grants`
16. `20261207085625_secure_admin_lookup_and_driver_offer_creation`
17. `20261207085716_enable_realtime_for_timovo_bookings_and_offers`
18. `20261207093803_national_service_area_foundation`
19. `20261207094017_enforce_national_dispatch_location_matching`
20. `20261207102243_add_secure_driver_trip_lifecycle`
21. `20261207102542_add_customer_pending_booking_cancellation`
22. `20261207102746_add_timovo_user_notifications`
23. `20261207105827_safer_pre_trip_cancellation`
24. `20261207110050_remove_legacy_pending_cancel_overload`
25. `20261207114915_driver_document_verification_workflow`
26. `20261207114927_notify_driver_document_reviews`
27. `20261207115009_lock_uploaded_driver_documents`
28. `20261207115113_secure_assigned_driver_identity`
29. `20261207115252_trip_safety_reports_and_admin_review`
30. `20261207115303_notify_safety_report_receipt_and_admins`
31. `20261207115540_verified_two_way_trip_ratings`
32. `20261207115730_trip_reputation_summary_functions`
33. `20261207120208_timovo_account_profile_and_photo_storage`
34. `20261207120509_safe_trip_counterpart_profile_rpc`
35. `20261207120612_timovo_message_policy_and_fk_index_tuning`
36. `20261207120639_lock_profile_role_and_system_fields`
37. `20261207120908_restrict_driver_booking_visibility_to_active_service_area`
38. `20261207121038_serialize_timovo_offer_acceptance_and_offer_submission`
39. `20261207121935_add_fare_snapshot_and_secure_payment_attempt_foundation`

## Why this matters

Without the exact migration source files and a tested restore path:

- A new developer or deployment environment cannot reliably recreate the database.
- A future change may accidentally duplicate or reverse an existing production change.
- A rollback may be unsafe because schema dependencies and data transformations are unknown.
- Security review cannot reliably map each live object to the migration that created or modified it.
- A disaster recovery restore may recover data but leave the application code and schema versions inconsistent.

## Required recovery procedure

### Phase 1 — preserve before reconstructing

1. Do not modify production schema or migration history.
2. Arrange a full database dump and a separate Storage-object backup.
3. Preserve current GitHub branch heads and repository commit history.
4. Save a read-only inventory of tables, columns, constraints, indexes, policies, triggers, functions, grants, buckets and storage policies.
5. Record the live migration history exactly as returned by Supabase.

### Phase 2 — recover authoritative migration SQL

1. Search the original development workstation, local Supabase CLI folders, terminal history and backups for the original `supabase/migrations/` files.
2. Inspect GitHub history and all relevant branches for deleted or uncommitted migration files.
3. Compare recovered files to the 39 live migration-history entries by exact version and name.
4. Mark every file as recovered, missing, ambiguous or mismatched.
5. Do not generate a migration file merely to make a missing history row appear complete.
6. If exact source cannot be recovered, create a clearly labelled baseline snapshot only after a schema-diff review; do not pretend it is the original historical migration.

### Phase 3 — prove reproducibility away from production

1. Restore a database dump into an isolated disposable PostgreSQL/Supabase environment.
2. Restore Storage objects and verify counts/checksums.
3. Rebuild the application using the intended Git commit and dependency versions.
4. Run schema comparison and application smoke tests.
5. Test signup, sign-in, customer booking, driver application, document review, offer/acceptance concurrency, cancellation, safety reports, messaging and payment-state handling.
6. Record restore duration, missing objects, failed tests and recovery steps.
7. Only then approve future migration work.

## Related live security findings

The current Supabase security issue report also returned:

- Leaked-password protection disabled (warning).
- 17 functions in the exposed `public` schema are callable by the authenticated role and use `SECURITY DEFINER`. Each function needs an intentional caller/authorization review. Do not blindly revoke all execution: legitimate customer and driver flows call some of these functions.
- These lint findings do not by themselves prove an exploit. Function-level checks, grants, search paths, table permissions and RLS must be reviewed together.

Relevant Supabase guidance:
- [Leaked password protection](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection)
- [Database linter: authenticated SECURITY DEFINER functions](https://supabase.com/docs/guides/database/database-linter?lint=0029_authenticated_security_definer_function_executable)

## Release gate

**NO-GO for public launch or further production migrations until:**

- A verified database and Storage backup exists.
- A restore test succeeds in an isolated environment.
- The exact migration source is recovered or a clearly documented baseline is approved.
- Live schema and source-controlled migrations are reconciled.
- Every authenticated SECURITY DEFINER function has an explicit authorization decision and regression tests.
- Leaked-password protection and other Auth controls are reviewed and enabled where supported without disrupting existing users.

## Scope and safety

This was a read-only inventory. No customer or driver records were queried. No database writes, migration applications, Auth configuration changes, storage changes, production deployments or account modifications were made.
