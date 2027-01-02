# TIMOVO unresolved migration effect audit

**Read-only inspection:** 29 December 2026  
**Repository commit inspected:** `3307744fbda18fc65aaef17985f29d18a0b342ef`  
**Hosted project:** `xgtqeoeuxlvqwyqyolki`

This audit compares selected objects from the 34 local migration filenames that do not have a normalized-name match in the hosted migration registry against the live PostgreSQL catalog. A present object is not automatically proof that every line of its migration is represented; a missing marker is evidence that the specific checked effect is absent. This is not a migration replay plan.

## Confirmed represented or superseded effects

| Local migration | Live observation | Classification |
|---|---|---|
| `20261214015500_clear_driver_presence_when_unavailable.sql` | Hosted `public.clear_driver_presence_when_unavailable()` deletes driver presence when the driver is unavailable or no longer approved. | Represented in current function. |
| `20261214140000_enforce_one_active_trip_per_driver.sql` | Hosted partial unique index `bookings_one_active_trip_per_driver_idx` exists with accepted/arrived/in-progress states. | Represented. |
| `20261214140000_restrict_internal_verification_helpers.sql` | Hosted `driver_has_current_license(uuid)` and `vehicle_has_current_documents(uuid)` deny EXECUTE to both anon and authenticated roles. | Represented. |
| `20261214141000_withdraw_offers_when_driver_unavailable.sql` | Hosted `clear_driver_presence_when_unavailable()` also rejects pending offers on unassigned pending bookings and creates passenger/driver notices. | Represented by later function replacement; do not replay by timestamp alone. |
| `20261214150000_exclude_busy_drivers_from_nearby_matching.sql` | Hosted `customer_find_nearby_drivers(...)` excludes drivers with accepted, arrived or in-progress bookings. | Represented in current discovery function. |
| `20261215084000_align_driver_fare_offer_identity_with_registered_driver.sql` | Hosted `driver_submit_fare_offer(...)` now rejects the legacy path and requires a server-issued FairFare quote. | Superseded by later FairFare enforcement; inspect current application call path before removing or restoring any RPC. |
| `20261215150000_add_booking_pickup_coordinates.sql` | Both `bookings.pickup_latitude` and `bookings.pickup_longitude` exist. | Represented. |
| `20261215180000_validate_trip_chat_message_length.sql` | Hosted constraint `trip_messages_body_length_check` enforces trimmed message length 1–1000. | Represented. |
| `20261223112000_allow_cleanup_of_unrecorded_parcel_evidence.sql` | Hosted storage policy `parcel_evidence_driver_remove_unrecorded_upload` exists with active-session, owner, assigned-driver, express-booking and unrecorded-object checks. | Represented. |

These checks resolve the above nine *specific effects*; they do not establish a one-to-one migration history.

## Confirmed missing effects

| Local migration | Checked live marker | Observation |
|---|---|---|
| `20261223150000_passenger_vehicle_approval_gate.sql` | `private.timovo_feature_flags`, `public.booking_vehicle_approvals`, `public.customer_review_assigned_vehicle(uuid,text)` | Absent. Passenger vehicle approval remains uninstalled and should stay disabled until UI, support and incident handling are ready. |
| `20261223160000_evidence_based_trip_no_show_disputes.sql` | `public.trip_no_show_reports`, `public.submit_trip_no_show_report(uuid,text)` | Absent. |
| `20261223170000_advanced_platform_foundations.sql` | `private.timovo_advanced_feature_gates`, anomaly/demand/incentive/matching/intercity foundation tables | Absent. These are disabled-by-default foundations, not launch blockers to activate. |
| `20261228190000_per_market_operational_readiness_detail.sql` | `car_ride_operational_data_ready` in `public.admin_get_launch_readiness()` | Absent. Current launch-readiness output does not include this per-market operational-data marker. |
| `20261228193000_scope_motorcycle_pilot_readiness_to_first_market.sql` | Ado-Ekiti motorcycle-pilot restriction in `public.admin_get_launch_readiness()` | Absent. |
| `20261228200000_require_core_service_controls_approval.sql` | Core-control `not_required` rejection in compliance write RPC | Not present in inspected hosted function. The hosted write function contains a general insurance-liability check marker, but does not contain the branch's explicit prohibition on waiving core controls. |
| `20261229050400_block_expired_service_compliance_evidence.sql` | `private.timovo_compliance_evidence_current(text,jsonb)` | Absent. Expiry-aware compliance snapshot helper is not installed. |
| `20261229060000_validate_service_compliance_expiry_on_write.sql` | `valid_until` validation in `public.admin_upsert_service_area_compliance(uuid,text,jsonb,text)` | Absent. |
| `20261229110000_secure_refund_request_reads_and_audit.sql` | `private.trip_refund_request_audit_events` and audit triggers | Absent. |
| `20261229120000_guard_payout_transfer_status_transitions.sql` | payout transfer transition guard function and trigger | Absent. |
| `20261229130000_snapshot_payout_recipient_for_transfer_reconciliation.sql` | `driver_payout_transfers.recipient_code_snapshot` | Absent. |
| `20261229150000_require_active_session_mfa_for_payout_recipient_reads.sql` | replacement direct-read policy | Not separately confirmed by this marker scan; inspect policy definition before classifying. |
| `20261229160000_revalidate_payout_before_transfer_claim.sql` | atomic payout claim revalidation marker | Absent in hosted function. |
| `20261229170000_require_active_session_for_refund_rpcs.sql` | active-session guards in all three refund RPCs | Not fully verified by this catalog-marker scan; review each live function body. |
| `20261229180000_serialize_refund_submission_with_payout_claim.sql` | booking → payment attempt → refund request lock-order marker | Absent in hosted function. |
| `20261229190000_require_current_documents_before_driver_online.sql` | current-document gates in `driver_set_availability(boolean)` | Branch replacement passed isolated PostgreSQL CI; hosted function remains unchanged pending safe migration reconciliation. |
| `20261229200000_require_current_service_area_compliance_before_trip_start.sql` | trip-start service-area compliance trigger | Absent. |
| `20261229200100_serialize_safety_document_submission_with_dispatch.sql` | driver/vehicle document-submission serialization triggers | Absent. |
| `20261229210000_prevent_superseded_vehicle_safety_document_approval.sql` | superseded vehicle-document approval trigger | Absent. |

## Partial / requires deeper policy diff

- `20261223180000_optimize_auth_rls_initplans.sql`: this migration rewrites multiple RLS policies, including payout, compensation, FairFare and parcel policies. The advisor still reports RLS initialization-plan warnings. The complete policy-by-policy definition diff has not yet been performed; do not classify the migration as applied or replay-safe.
- `20261229070000_require_mfa_for_direct_admin_payout_ledger_reads.sql`, `20261229080000_require_mfa_for_direct_payout_transfer_reads.sql`, `20261229090000_require_mfa_for_direct_payment_dispute_reads.sql`, and `20261229100000_require_active_session_for_compensation_reads.sql`: policy names alone are insufficient. The hosted policy predicates must be compared with the branch's active-session/MFA predicates before deciding whether they are absent, partially represented or superseded.
- `20261229140000_require_complete_trip_payout_snapshots.sql`: the previously checked snapshot constraint exists, but the exact constraint definition and all generated-column/transfer-amount arithmetic still need comparison with the local migration.
- `20261229150000_require_active_session_mfa_for_payout_recipient_reads.sql`: inspect all SELECT policies on `driver_payout_recipients` before deciding if it is represented.

## Safe next steps

1. Finish the live definition comparison for the partial-policy items above.
2. Recover or reconstruct a schema-only baseline from the hosted database; the remote registry contains many names not present locally.
3. In a disposable Supabase project, apply the baseline and only the explicitly classified pending migrations in dependency order.
4. Run the existing PostgreSQL integration suites and verify function grants, RLS, triggers, indexes, generated columns and rollback behavior.
5. Only after a clean rehearsal, present the exact production migration batch for approval.

**No production schema, data, function, policy, migration registry, Auth setting, Paystack action or deployment was changed during this audit.**


## Follow-up: direct financial-table RLS policy comparison

A read-only inspection of the actual hosted `pg_policies` rows found the following exact predicates:

| Table | Hosted policy | Current predicate | Branch control still missing in hosted policy |
|---|---|---|---|
| `driver_payout_ledger` | `driver_reads_own_payout_ledger` | `driver_id = auth.uid()` | Active TIMOVO session |
| `driver_payout_ledger` | `admin_reads_payout_ledger` | admin membership only | Active TIMOVO session + JWT aal2 MFA |
| `driver_payout_transfers` | `driver_reads_own_payout_transfers` | `driver_id = auth.uid()` | Active TIMOVO session |
| `driver_payout_recipients` | `driver_reads_own_payout_recipient` | `driver_id = auth.uid()` | Active TIMOVO session; admin MFA boundary |
| `driver_payment_disputes` | `driver_read_own_payment_disputes` | `driver_id = (select auth.uid())` | Active TIMOVO session |
| `driver_cancellation_compensations` | `driver_reads_own_cancellation_compensation` | `driver_id = auth.uid()` | Active TIMOVO session |
| `trip_refund_requests` | `trip_refund_requests_select_own_or_admin` | passenger ownership OR admin aal2 | Explicit active-session predicate within this permissive SELECT policy |

**Important RLS interaction:** `trip_refund_requests` also has an ALL policy requiring an active session. PostgreSQL permissive policies are OR-combined for the same command, so the separate SELECT policy can independently grant access without the ALL policy's session predicate. The branch's replacement SELECT policy must itself require the active session; relying on the ALL policy does not close the gap.

These are confirmed hosted-policy gaps relative to the branch's intended controls, not merely migration-name mismatches. The branch already contains the corresponding MFA/session migrations and integration tests, but they have not been applied to the hosted project. Treat payout, recipient, dispute, compensation and refund-request direct table reads as a high-priority production security remediation. No live policy was altered because that could change account access and must be rehearsed and explicitly approved first.


## Follow-up: exact payout/refund migration effect classification — 29 December 2026

A fresh read-only comparison of the hosted Supabase catalog and live function bodies against the unresolved branch migrations produced the following classifications. These are schema/function-effect findings, not permission to apply migrations.

| Local migration | Hosted effect observed | Classification |
|---|---|---|
| `20261229070000_require_mfa_for_direct_admin_payout_ledger_reads.sql` | Driver ledger SELECT policy lacks active-session check; admin SELECT policy has admin membership only and lacks both active-session and aal2 MFA checks. | **Genuinely pending** |
| `20261229080000_require_mfa_for_direct_payout_transfer_reads.sql` | Driver transfer SELECT policy checks ownership only; no active-session predicate. No corresponding admin SELECT policy was present in the inspected policy set. | **Genuinely pending** |
| `20261229090000_require_mfa_for_direct_payment_dispute_reads.sql` | Driver SELECT policy checks ownership only; active-session predicate absent. The migration's admin policy was not present in the inspected policy set. | **Genuinely pending** |
| `20261229100000_require_active_session_for_compensation_reads.sql` | Driver compensation SELECT policy checks ownership only; active-session predicate absent. | **Genuinely pending** |
| `20261229110000_secure_refund_request_reads_and_audit.sql` | The permissive SELECT policy still grants passenger/admin visibility without an active-session predicate. Private audit table and its write/immutability triggers were absent. | **Genuinely pending** |
| `20261229120000_guard_payout_transfer_status_transitions.sql` | No hosted payout status-transition guard trigger was found on `driver_payout_transfers`. | **Genuinely pending** |
| `20261229130000_snapshot_payout_recipient_for_transfer_reconciliation.sql` | `recipient_code_snapshot` column is absent; hosted claim RPC does not lock an active recipient or snapshot its recipient code. | **Genuinely pending** |
| `20261229140000_require_complete_trip_payout_snapshots.sql` | Hosted `driver_payout_transfers_trip_earnings_snapshot_check` exists and its definition matches the local required booking/payment/quote/gross/fee/net/commission/amount constraints. | **Already represented for the inspected constraint**; do not replay solely to recreate it. |
| `20261229150000_require_active_session_mfa_for_payout_recipient_reads.sql` | Hosted `driver_reads_own_payout_recipient` policy checks `driver_id = auth.uid()` only; active-session enforcement is absent. | **Genuinely pending** |
| `20261229160000_revalidate_payout_before_transfer_claim.sql` | Hosted `admin_claim_driver_payout_transfer` checks admin session/MFA and claims a prepared row, but does not lock/revalidate the booking, successful payment set, refund requests, accepted offer, FairFare quote, or compensation eligibility before initiation. | **Genuinely pending** |
| `20261229170000_require_active_session_for_refund_rpcs.sql` | All three hosted refund RPCs already contain active-session checks; the admin list/decision RPCs also enforce administrator MFA. The hosted passenger RPC additionally verifies the profile role and selects the newest successful refundable payment, rather than the newest attempt of any status. | **Already represented for the session guard; local file was amended to preserve the stronger hosted passenger-role/payment-selection behavior. Do not replay until full function equivalence is confirmed.** |
| `20261229180000_serialize_refund_submission_with_payout_claim.sql` | Hosted claim RPC locks the refund request before its payment row and does not follow the branch's booking → payment attempt → refund request order or the associated identity revalidation. | **Genuinely pending** |

The branch migration `20261229170000_require_active_session_for_refund_rpcs.sql` was corrected to retain the hosted passenger-profile role check and select the newest successful, partially refunded payment with a remaining refundable balance. A matching source regression was added to `scripts/test-passenger-payment-recovery.mjs`. The two branch commits are `fa151226f9cfb89ae01311c9974662583fcf569d` and `0cbb3a2b6ccd5a43f0626865f0cfbb812e00c68b`. CI for these two new commits has not yet been observed; do not mark the new assertions as passed until a run completes.

**Production remains untouched.** This audit used catalog and function-definition reads only. No policies, functions, triggers, columns, rows, migration history, Paystack operations or deployments were changed.
