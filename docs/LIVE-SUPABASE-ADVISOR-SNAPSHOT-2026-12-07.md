# TIMOVO Live Supabase Advisor Snapshot

Date: 2026-12-07
Project: xgtqeoeuxlvqwyqyolki
Region: eu-west-1
Status: Read-only advisor run; no changes applied.

## Security findings

### 1. SECURITY DEFINER RPCs callable by authenticated role
Supabase advisor reports 17 functions in public schema that are executable by authenticated users while marked SECURITY DEFINER. This is a warning requiring manual authorization review, not proof that all 17 are exploitable. Some are intentionally authenticated RPCs whose function body must enforce caller identity, ownership, admin membership, and allowed state transitions.

Examples reported:
- admin_review_trip_safety_report
- admin_set_driver_verification
- admin_set_service_city_active
- customer_accept_driver_offer
- customer_cancel_assigned_booking
- customer_cancel_pending_booking
- customer_get_assigned_driver_details
- driver_cancel_assigned_booking
- driver_set_availability
- driver_set_service_area
- driver_set_vehicle_arrangement
- driver_update_trip_status
- get_my_trip_rating_summary
- get_trip_counterpart_profile
- get_trip_counterpart_reputation
- submit_trip_review
- submit_trip_safety_report

Required response:
- Review every function body for explicit auth.uid() and ownership checks.
- Confirm every admin RPC checks the server-controlled admin_users allow-list and does not trust user-editable metadata.
- Confirm fixed/empty search_path and fully qualified object references.
- Check EXECUTE grants for anon, authenticated and service_role. Revoke unnecessary EXECUTE privileges.
- Do not blindly revoke authenticated EXECUTE from customer/driver workflows; that could break the application. Restrict only after function-by-function authorization tests.
- Test as anon, ordinary passenger, driver owner, unrelated driver and admin.
- Run advisors again after any reviewed changes.

### 2. Leaked password protection disabled
Advisor reports Supabase Auth leaked-password protection is disabled. It checks passwords against HaveIBeenPwned. The previously reviewed account plan does not expose this as an available Free-tier control. Do not upgrade or spend money without the user's explicit financial approval. Record this as a residual security risk and strengthen other free account protections.

## Performance findings

### 1. Missing index on payment payer foreign key
Advisor reports `trip_payment_attempts.payer_id` has no covering index. Add a narrow index only after backup/restore and payment schema changes are safely planned. Existing RLS payer SELECT policy makes this index a likely useful optimization.

### 2. Unused indexes
Advisor reports 16 indexes not used in current observed workload, including indexes on bookings, trip_updates, vehicles, driver_locations, trip_messages, notifications, driver_verification_documents, trip_reviews and trip_safety_reports. This is not a reason to drop them now: current row counts and workload are tiny, so low usage is expected. Preserve indexes until production-like query plans and workload measurements justify changes.

### 3. Multiple permissive policies
Advisor reports multiple SELECT policies on:
- admin_users
- driver_verification_documents
- trip_reviews
- trip_safety_reports

This is a performance advisory. The policies may intentionally combine owner and admin visibility. Review for equivalent predicates and avoid collapsing policies in a way that changes access. No policy changes were made.

## Health
Health advisor returned no findings at the time of inspection. This does not establish launch readiness, operational support, backup integrity, or payment correctness.

## Production impact
- Read-only checks only.
- No SQL or migration applied.
- No RLS, grants, Auth settings, Storage, Edge Functions, secrets, payments, or deployments changed.
- No cost incurred.

## Launch effect
These findings add review tasks but do not clear the existing P0 blockers. TIMOVO remains NO-GO for public launch/live payments until payment integrity, backup/restore, vehicle approval, real-device testing, and operational safety gates pass.
