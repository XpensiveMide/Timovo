# TIMOVO migration effect ledger — 31 December 2026

## Scope and method

This is the first evidence-backed disposition batch from the 67 unmatched branch migration filenames. It compares four branch migrations against read-only production PostgreSQL catalog definitions, policy predicates and trigger/function state. It does not infer equivalence from names alone.

Production project: TIMOVO Supabase project `xgtqeoeuxlvqwyqyolki`.
Branch: `product/complete-workspace-structure`.
Inspection date: 31 December 2026.

No production data, schema, migration registry, Storage, payment or dispatch state was changed.

## Verified batch A — four late-December migrations

| Branch migration | Production evidence | Disposition |
|---|---|---|
| `20261231001000_gate_new_booking_notifications_on_service_compliance.sql` | Production trigger `trg_notify_dispatch_ready_drivers_of_new_booking` exists and calls `public.notify_dispatch_ready_drivers_of_new_booking()`. The live function checks active city, driver/vehicle approval and fresh location, but does **not** call `private.timovo_service_area_dispatch_approved(city,state,service_mode)`; it also still tells drivers to “send a fare offer”. Branch version adds explicit car_ride/motorcycle_parcel mapping, service-area approval check and driver-sets-fare wording. | **Needs production rollout; effect absent in live function.** Preserve existing trigger attachment; review exact dependency and test both car and motorcycle paths before any rollout. |
| `20261231002000_offline_drivers_when_service_compliance_is_revoked.sql` | Read-only production function/trigger inventory found none of the branch functions `timovo_offline_drivers_without_compliant_service`, `timovo_reconcile_service_compliance_driver_presence`, `timovo_reconcile_driver_presence_after_city_change`, `timovo_reconcile_driver_presence_after_driver_change`, or `timovo_reconcile_driver_after_trip_status_change`; no matching compliance-revocation presence triggers were present. | **Needs production rollout; effect absent.** Must test preserving active trips and taking drivers offline after trip completion/revocation. |
| `20261231003000_revalidate_parcel_rider_before_pickup.sql` | Production `public.driver_update_parcel_delivery(uuid,text,text)` exists and checks active TIMOVO session, approved driver and assigned express/motorcycle booking. Its live `picked_up` transition does not recheck current driver licence, assigned vehicle documents or current city/service approval. Branch migration adds all three checks immediately before pickup and retains completion/PIN logic. | **Needs production rollout; effect absent in live pickup transition.** Test stale licence, replaced/expired vehicle evidence, revoked city approval and valid pickup; preserve already-collected parcel completion behavior. |
| `20261231004000_require_active_sessions_for_financial_direct_reads.sql` | Production policies on `driver_payout_ledger`, `driver_payout_transfers`, `driver_payout_recipients`, `driver_payment_disputes`, and `driver_cancellation_compensations` are owner-only but omit `private.timovo_session_is_active()`. The ledger admin SELECT policy checks admin membership but omits AAL2. The live `trip_refund_requests` table already has a separate restrictive ALL policy enforcing active session in USING and WITH CHECK, so the branch refund SELECT recreation is not independently required to achieve session gating. | **Needs production rollout for five driver financial tables; partial effect already represented for refunds.** Test owner access, revoked session, unrelated driver, admin AAL1/AAL2 and ensure the existing refund restrictive policy remains intact. |

## Important distinctions

- “Needs production rollout” is an evidence-based finding that the specific branch behavior was not found in the live catalog at inspection time. It is not approval to deploy.
- The 310010 live function has a related dispatch notification implementation, but its missing service-area compliance check is a meaningful security/operational difference; it is not equivalent.
- The 310020 trigger-based revocation/offline reconciliation behavior was absent from the inspected production function/trigger inventory.
- The 310030 live parcel RPC is an earlier implementation, not an equivalent implementation of the branch pre-pickup revalidation.
- For 310040, the refund table must not be reported as wholly unprotected: its restrictive active-session policy remains effective alongside its permissive SELECT policy.
- These are only four of the 67 unmatched branch filenames. The other 63 remain unclassified until their own source and live effect comparisons are completed.

## Release constraints

Do not apply these migrations individually or as a batch until the full dependency graph, migration collision history, schema replay and integrated regression suite have been reviewed. Keep the current branch and production state separate. No production migration or release is authorized by this ledger.

## Verified batch B — five final reconciliation migrations

| Branch migration | Production evidence | Disposition |
|---|---|---|
| `20261231220000_require_exact_service_vehicle_pair_for_driver_offers.sql` | Production already has the enabled `timovo_guard_driver_offer_service_area` trigger on `driver_offers`. Its function validates the exact supported pair (ride+car, express+motorcycle) and checks city/service approval. The branch migration only defines a second helper, `private.guard_driver_offer_service_compliance()`; it does not attach a trigger. | **Effect already represented by a different live trigger; branch helper is unattached.** Do not apply as written: it adds no enforcement and leaves an unused privileged function. If retained, remove or explicitly justify it and add a regression proving the existing trigger blocks all invalid pairings. |
| `20261231230000_reconcile_driver_cancellation_mfa_and_actor_role.sql` | Production already has `driver_cancellation_reviews.cancelled_by_role` NOT NULL DEFAULT 'unknown'. Production compensation-decision SECURITY DEFINER function already checks active session, admin membership and AAL2. The live policy inventory has no `admin_manage_cancellation_reviews` or `admin_manage_payment_disputes` policy. | **Partially represented.** Column and RPC MFA behavior already exist; new direct-admin ALL policies are absent. Before any rollout, prove direct table privileges are needed and test least-privilege/RLS behavior; do not treat the migration as wholly missing or wholly applied. |
| `20261231240000_reconcile_declined_driver_compensation_amount.sql` | Production already has `driver_cancellation_compensation_amount_valid` with the same declined=NULL / approved-or-paid=positive invariant. The live `admin_decide_driver_cancellation_compensation` function has the same active-session, MFA, validation, row-lock, duplicate guard and null amount for declined decisions as the branch definition. | **Effect already represented.** The migration is redundant against the inspected production state. Do not replay it; retain it only as a forward-recovery record if its migration-history rationale is still needed. |
| `20261231250000_reconcile_fairfare_readiness_rpc.sql` | Production already has `admin_get_fairfare_readiness()` with active-session and AAL2 gates. The live function is stricter than the branch replacement: it additionally validates NGN cost-profile currency, non-null vehicle access cost, trip-time and fuel buffers, and bounds observed/verified timestamps to not be in the future. The branch version omits those validations. | **Do not apply as written — regression risk.** The live effect exists and is stricter. If this file is intended to resolve a historical version collision, revise it so it preserves or strengthens every live invariant, then test a production-definition-to-branch diff in isolation. |
| `20261231260000_reconcile_driver_set_fare_payouts.sql` | Production `admin_prepare_trip_earnings_payout` still accepts agreed fare matching any of `offered_fare`, `passenger_counter_fare`, or `driver_counter_fare`. Production `admin_claim_driver_payout_transfer` only changes prepared to initiating and does not repeat payment, refund, accepted-offer, FairFare quote, or compensation checks. Branch migration requires exact driver-offered fare and repeats payment/refund/quote/recipient/compensation snapshot checks under row locks. | **Needs production rollout after full payout regression.** This is a meaningful hardening gap, not an already-represented effect. Exercise successful and adversarial cases, idempotency, refund races and concurrency before considering release. |

### Batch B interpretation

- One file (3122) is functionally redundant because the live trigger already enforces the rule and the branch migration does not attach its new helper.
- One file (3123) is only partially represented; the database column and SECURITY DEFINER RPC MFA gate exist, but its two proposed direct-admin policies do not.
- One file (3124) is already represented by the live constraint and RPC.
- One file (3125) must not be applied in its current form because it would replace a stricter production readiness RPC with a weaker version.
- One file (3126) closes a confirmed driver-set-fare payout enforcement gap, subject to comprehensive isolated payout regression.

This batch is read-only production comparison plus branch-source review. No migration was applied and no live object was changed.
