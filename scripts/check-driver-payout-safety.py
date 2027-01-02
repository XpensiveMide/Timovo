#!/usr/bin/env python3
"""Static regression checks for TIMOVO driver payout and settlement safety."""
from pathlib import Path
import sys
prepare=Path("supabase/migrations/20261223061000_secure_trip_earnings_payout_preparation.sql").read_text()
compensation=Path("supabase/migrations/20261223043000_driver_payout_transfer_tracking.sql").read_text()
candidates=Path("supabase/migrations/20261223064000_admin_trip_earnings_payout_candidates.sql").read_text()
payout_migration=Path("supabase/migrations/20261223065000_idempotent_trip_earnings_transfer_webhooks.sql").read_text()
init=Path("supabase/functions/admin-initiate-driver-payout/index.ts").read_text()
reconcile_endpoint=Path("supabase/functions/admin-reconcile-driver-payout/index.ts").read_text()
finalize=Path("supabase/functions/admin-finalize-driver-payout/index.ts").read_text()
webhook=Path("supabase/functions/paystack-webhook/index.ts").read_text()
webhook_helpers=Path("supabase/functions/paystack-webhook/helpers.ts").read_text()
transfer_state=Path("supabase/migrations/20261229120000_guard_payout_transfer_status_transitions.sql").read_text()
recipient_snapshot=Path("supabase/migrations/20261229130000_snapshot_payout_recipient_for_transfer_reconciliation.sql").read_text()
snapshot_constraints=Path("supabase/migrations/20261229140000_require_complete_trip_payout_snapshots.sql").read_text()
claim_revalidation=Path("supabase/migrations/20261229160000_revalidate_payout_before_transfer_claim.sql").read_text()
fare_reconciliation=Path("supabase/migrations/20261231260000_reconcile_driver_set_fare_payouts.sql").read_text()
transfer_state_test=Path("supabase/tests/payout_transfer_state_machine_test.sql").read_text()
ledger_integration_test=Path("supabase/tests/trip_earnings_payout_ledger_idempotency_test.sql").read_text()
ledger=Path("supabase/migrations/20261223034500_verified_driver_payout_ledger.sql").read_text()
statement=Path("supabase/migrations/20261223091000_driver_earnings_statement_read_model.sql").read_text()
ledger_mfa=Path("supabase/migrations/20261229070000_require_mfa_for_direct_admin_payout_ledger_reads.sql").read_text()
transfer_mfa=Path("supabase/migrations/20261229080000_require_mfa_for_direct_payout_transfer_reads.sql").read_text()
recipient_mfa=Path("supabase/migrations/20261229150000_require_active_session_mfa_for_payout_recipient_reads.sql").read_text()
financial_reads=Path("supabase/migrations/20261231004000_require_active_sessions_for_financial_direct_reads.sql").read_text()
dispute_mfa=Path("supabase/migrations/20261229090000_require_mfa_for_direct_payment_dispute_reads.sql").read_text()
compensation_mfa=Path("supabase/migrations/20261229100000_require_active_session_for_compensation_reads.sql").read_text()
refund_security=Path("supabase/migrations/20261229110000_secure_refund_request_reads_and_audit.sql").read_text()
refund_submit=Path("supabase/functions/admin-submit-trip-refund/index.ts").read_text()
refund_claim=Path("supabase/migrations/20261221090800_refund_submission_reconciliation_only.sql").read_text()
refund_helpers=Path("supabase/functions/admin-submit-trip-refund/refund_submission_helpers.ts").read_text()
webhook=Path("supabase/functions/paystack-webhook/index.ts").read_text()
app=Path("index.html").read_text()
checks={
 "payout preparation requires an active TIMOVO session": "private.timovo_session_is_active()" in prepare,
 "payout preparation requires administrator MFA": "Administrator MFA required" in prepare and "aal2" in prepare,
 "cancellation compensation payout preparation requires active session, admin membership and MFA": "private.timovo_session_is_active()" in compensation and "public.admin_users" in compensation and "aal2" in compensation and "Administrator MFA required" in compensation,
 "cancellation compensation preparation is idempotent and only for approved compensation": "v_comp.decision_status<>'approved'" in compensation and "where t.compensation_id=p_compensation_id" in compensation and "compensation_id uuid unique" in compensation,
 "payout transfer claim requires active session, admin membership and MFA": "private.timovo_session_is_active()" in fare_reconciliation and "public.admin_users" in fare_reconciliation and "aal2" in fare_reconciliation and "Administrator MFA required" in fare_reconciliation,
 "payout candidate list excludes duplicate passenger charges and invalid FairFare rates": "select count(*) from public.trip_payment_attempts" in candidates and ")=1" in candidates and "q.commission_rate is not null" in candidates and "q.commission_rate between 0 and 0.25" in candidates,
 "only completed NGN trips qualify": "v_booking.status<>'completed'" in prepare and "v_booking.currency<>'NGN'" in prepare,
 "accepted offer, driver, vehicle and fare must match": "o.driver_id=v_booking.driver_id" in prepare and "o.vehicle_id=v_booking.vehicle_id" in prepare and "o.status='accepted'" in prepare,
 "passenger and driver workspaces no longer read legacy counteroffer fields": "passenger_counter_fare" not in app and "driver_counter_fare" not in app and "negotiation_status" not in app,
 "payout preparation and transfer claim accept only the driver-submitted fare": "v_booking.agreed_fare = o.offered_fare" in fare_reconciliation and "v_booking.agreed_fare=o.offered_fare" in fare_reconciliation and "v_booking.agreed_fare IN (o.offered_fare" not in fare_reconciliation and "v_booking.agreed_fare=o.offered_fare" in claim_revalidation,
 "consumed FairFare quote must match accepted offer": "q.consumed_offer_id=v_offer.id" in prepare and "q.consumed_at is not null" in prepare,
 "exactly one successful passenger payment is required": "if v_success_count<>1" in prepare and "v_payment.amount<>v_booking.agreed_fare" in prepare,
 "refunded or incomplete payments cannot fund payout": "v_payment.amount_refunded<>0" in prepare and "v_payment.paid_at is null" in prepare,
 "active NGN payout recipient is required": "r.status='active'" in prepare and "r.currency='NGN'" in prepare,
 "driver net must satisfy FairFare earnings floor": "v_net<v_quote.required_driver_net" in prepare,
 "one earnings payout per booking and payment attempt": "driver_payout_transfers_trip_earnings_booking_uidx" in prepare and "driver_payout_transfers_payment_attempt_uidx" in prepare,
 "transfer endpoint authenticates user and active session": "auth.getUser(token)" in init and "timovo_validate_active_session" in init,
 "driver payout fare and net comparisons use integer kobo": "Math.round(Number(transfer.driver_net)*100)!==Number(transfer.amount_kobo)" in init and "Math.round(Number(transfer.gross_fare)*100)!==Math.round(Number(transfer.platform_fee)*100)+Math.round(Number(transfer.driver_net)*100)" in init,
 "transfer endpoint rechecks completed booking and passenger payment": "booking.status!==\"completed\"" in init and "payment.status!==\"succeeded\"" in init and "amount_refunded" in init,
 "Paystack transfer initiation is locked after claim": "admin_claim_driver_payout_transfer" in init and "claimed.status!==\"initiating\"" in init,
 "Paystack response must match reference amount currency and original recipient snapshot": "tx?.reference!==transfer.reference" in init and "tx?.recipient?.recipient_code!==payoutRecipientCode" in init and "recipient_code_snapshot" in init and "tx?.currency!==\"NGN\"" in init,
 "unverifiable initiation response stays locked without unsupported status": "p_status:\"rejected\"" not in init and "remains locked for manual reconciliation" in init and "status:\"initiating\"" in init,
 "live transfer initiation is not assumed from a queued request": "No transfer was initiated" in init and "manual reconciliation" in init,
 "live driver payouts require both explicit live release switches": 'paystack.startsWith("sk_live_")' in init and "PAYSTACK_ALLOW_LIVE_PAYMENTS" in init and "PAYSTACK_ALLOW_LIVE_PAYOUTS" in init,
 "reconciliation endpoint authenticates active admin MFA session": "admin_list_driver_payout_transfers" in reconcile_endpoint and "timovo_validate_active_session" in reconcile_endpoint and "Administrator MFA is required" in reconcile_endpoint,
 "reconciliation endpoint only performs Paystack GET verification": 'method:"GET"' in reconcile_endpoint and 'api.paystack.co/transfer/verify/' in reconcile_endpoint and 'api.paystack.co/transfer",' not in reconcile_endpoint,
 "reconciliation requires exact reference amount NGN and original recipient snapshot": "tx?.reference!==transfer.reference" in reconcile_endpoint and "Number(tx?.amount)!==Number(transfer.amount_kobo)" in reconcile_endpoint and 'tx?.currency!=="NGN"' in reconcile_endpoint and "tx?.recipient?.recipient_code!==recipientCodeSnapshot" in reconcile_endpoint and "recipient_code_snapshot" in reconcile_endpoint,
 "reconciliation never auto-retries unresolved transfer": "do not initiate another transfer" in reconcile_endpoint and '["initiating","pending"].includes' in reconcile_endpoint,
 "admin UI exposes read-only reconciliation for unresolved transfers": 't.status==="initiating"||t.status==="pending"' in app and 'admin-reconcile-driver-payout' in app and "no new transfer" in app,
 "OTP finalization requires admin MFA queue": "admin_list_driver_payout_transfers" in finalize and "row.status!==\"otp\"" in finalize,
 "live payout OTP finalization requires both explicit live release switches": 'paystack.startsWith("sk_live_")' in finalize and "PAYSTACK_ALLOW_LIVE_PAYMENTS" in finalize and "PAYSTACK_ALLOW_LIVE_PAYOUTS" in finalize,
 "OTP payout is independently verified against original recipient snapshot": "transfer/finalize_transfer" in finalize and "transfer/verify/" in finalize and "recipient_code_snapshot" in finalize and "tx?.recipient?.recipient_code!==recipientCodeSnapshot" in finalize,
 "webhook verifies signed event with replay window": "verifyPaystackSignature" in webhook and "await verifyPaystackSignature" in webhook and "Paystack-Signature" in webhook_helpers and "Math.abs(nowSeconds - ts) > 300" in webhook_helpers,
 "webhook independently verifies Paystack transfer details against original recipient": "tx?.status !== expectedStatus" in webhook and "tx?.recipient?.recipient_code !== recipientCodeSnapshot" in webhook and "recipient_code_snapshot" in webhook,
 "only service role can record verified transfer events": "coalesce(auth.role(),'')<>'service_role'" in payout_migration and "grant execute on function public.record_paystack_driver_transfer_event" in payout_migration,
 "duplicate successful webhooks are idempotent": "if exists(select 1 from public.driver_payout_ledger l" in payout_migration and "return;" in payout_migration,
 "reversal creates a separate audit record": "insert into public.driver_payout_reversals" in payout_migration and "provider_status='reversed'" in payout_migration,
 "payout ledger is readable only by owner or MFA admin": "driver_reads_own_payout_ledger" in ledger and "admin_reads_payout_ledger" in ledger,
 "driver payout ledger reads require an active session": "drop policy if exists driver_reads_own_payout_ledger" in ledger_mfa and "private.timovo_session_is_active()" in ledger_mfa and "driver_id=auth.uid()" in ledger_mfa,
 "direct admin payout ledger reads require active session and aal2": "coalesce(auth.jwt()->>'aal','aal1')='aal2'" in ledger_mfa and "drop policy if exists admin_reads_payout_ledger" in ledger_mfa,
 "all direct financial reads require a live TIMOVO session": all(x in financial_reads for x in ["driver_payout_ledger","driver_payout_transfers","driver_payout_recipients","driver_payment_disputes","driver_cancellation_compensations","trip_refund_requests"]) and financial_reads.count("private.timovo_session_is_active()")>=10,
 "payout recipient reads require driver ownership or active-session MFA admin": "private.timovo_session_is_active()" in recipient_mfa and "driver_id=auth.uid()" in recipient_mfa and "aal2" in recipient_mfa and "Admin without MFA read payout recipient" in Path("supabase/tests/payout_ledger_rls_integration.sql").read_text() and "Revoked admin session read payout recipient" in Path("supabase/tests/payout_ledger_rls_integration.sql").read_text() and "Driver with revoked session read payout recipient" in Path("supabase/tests/payout_ledger_rls_integration.sql").read_text() and "Driver with revoked session read payout ledger" in Path("supabase/tests/payout_ledger_rls_integration.sql").read_text() and "Driver with revoked session read payout transfers" in Path("supabase/tests/payout_ledger_rls_integration.sql").read_text() and "Driver with revoked session read compensation" in Path("supabase/tests/payout_ledger_rls_integration.sql").read_text(),
 "payout transfer reads require active sessions for drivers": "drop policy if exists driver_reads_own_payout_transfers" in transfer_mfa and "private.timovo_session_is_active()" in transfer_mfa and "driver_id=auth.uid()" in transfer_mfa,
 "direct admin payout transfer reads require active session and aal2": "coalesce(auth.jwt()->>'aal','aal1')='aal2'" in transfer_mfa and "drop policy if exists admin_reads_payout_transfers" in transfer_mfa,
 "driver payment dispute reads require an active session": "drop policy if exists driver_read_own_payment_disputes" in dispute_mfa and "private.timovo_session_is_active()" in dispute_mfa and "driver_id=(select auth.uid())" in dispute_mfa,
 "direct admin dispute read and write requires active session and aal2": "drop policy if exists admin_manage_payment_disputes" in dispute_mfa and "coalesce(auth.jwt()->>'aal','aal1')='aal2'" in dispute_mfa and "with check" in dispute_mfa,
 "driver cancellation compensation reads require an active session": "drop policy if exists driver_reads_own_cancellation_compensation" in compensation_mfa and "private.timovo_session_is_active()" in compensation_mfa and "driver_id=auth.uid()" in compensation_mfa,
 "refund request direct reads require active session and admin MFA": "drop policy if exists trip_refund_requests_select_own_or_admin" in refund_security and "private.timovo_session_is_active()" in refund_security and "aal2" in refund_security,
 "refund request changes create append-only audit events": "create table if not exists private.trip_refund_request_audit_events" in refund_security and "after insert or update on public.trip_refund_requests" in refund_security,
 "refund audit history cannot be updated or deleted": "before update or delete on private.trip_refund_request_audit_events" in refund_security and "Refund audit events are append-only" in refund_security,
 "refund approved state is the only state that can claim a new provider submission": "if v_request.status='approved' then" in refund_claim and "v_action := 'submit';" in refund_claim and "v_request.status in ('processing','needs_attention')" in refund_claim and "v_action := 'reconcile';" in refund_claim,
 "refund timeout and ambiguous POST results switch to lookup-only reconciliation": "claim.action === \"reconcile\"" in refund_submit and "https://api.paystack.co/refund" in refund_submit and "submission_timeout_unconfirmed" in refund_submit and "TIMOVO has paused further submissions" in refund_submit,
 "refund reconciliation never resubmits a provider refund": "findExistingRefund(fetch, secret, claim)" in refund_submit and "No verifiable Paystack refund was found. TIMOVO has not resubmitted it" in refund_submit,
 "refund lookup requires exactly one matching provider refund and exact transaction identity": "matches.length!==1" in refund_helpers and "validateRefundMatch(matches[0],Number(tx.id),claim)" in refund_helpers,
 "payout initiation timeout keeps the original reference locked": "AbortSignal.timeout(12000)" in init and "Paystack response timed out" in init and "locked against duplicate initiation" in init,
 "payout reconciliation is read-only and never posts a replacement transfer": 'method:"GET"' in reconcile_endpoint and 'api.paystack.co/transfer/verify/' in reconcile_endpoint and 'api.paystack.co/transfer",' not in reconcile_endpoint and "do not initiate another transfer" in reconcile_endpoint,
 "Paystack webhook authenticates signature before processing events": "if (!valid) return new Response(\"Invalid signature\", { status: 401 });" in webhook and "verifyPaystackSignature" in webhook and "constantTimeEqual" in webhook_helpers,
 "refund webhook cannot roll processed requests back": "canApplyRefundWebhookTransition(request.status, refundStatus)" in webhook and "processed: []" in webhook_helpers and "processed" in webhook_helpers and "canApplyRefundWebhookTransition" in webhook_helpers,
 "payout endpoints report only the persisted transfer state": "storedState.status!==providerStatus" in init and "storedState.status!==providerStatus" in reconcile_endpoint and "storedState.status!==status" in finalize and "reconciliationRequired:true" in init and "reconciliationRequired:true" in reconcile_endpoint and "reconciliationRequired:true" in finalize,
 "payout webhook ignores stale events against terminal transfer state machine": "timovo_payout_transfer_status_transition_allowed(v_transfer.status,p_status)" in payout_migration and "stale provider event must not reopen any terminal transfer state" in payout_migration and "stale pending event reopened a failed payout" in ledger_integration_test,
 "payout transfer state machine makes failed and reversed states terminal": "when p_old in ('failed','reversed','rejected') then false" in transfer_state and "when p_old = 'success' then p_new = 'reversed'" in transfer_state and "p_new in ('pending','otp','success','failed','rejected')" in transfer_state and "Rejected transfer was reopened" in transfer_state_test and "before update of status on public.driver_payout_transfers" in transfer_state and "Failed transfer was reopened" in transfer_state_test and "Reversed transfer was reopened" in transfer_state_test,
 "payout claim recipient snapshot is covered by PostgreSQL integration": "\\ir ../migrations/20261229130000_snapshot_payout_recipient_for_transfer_reconciliation.sql" in transfer_state_test and "RCP_ORIGINAL001" in transfer_state_test and "RCP_UPDATED002" in transfer_state_test and "Payout claim did not preserve the original recipient identity" in transfer_state_test,
 "payout claim atomically rechecks trip, exact passenger payment, accepted offer and FairFare quote": "FOR UPDATE" in claim_revalidation and "Exactly one successful Paystack passenger payment is required at transfer claim" in claim_revalidation and "IF EXISTS (" in claim_revalidation and "amount_refunded<>0" in claim_revalidation and "status<>'completed'" in claim_revalidation and "status='accepted'" in claim_revalidation and "consumed_offer_id=v_offer.id" in claim_revalidation and "required_driver_net IS NULL" in claim_revalidation and "recipient_code_snapshot=v_recipient.recipient_code" in claim_revalidation and "Payout claim accepted a refunded passenger payment" in ledger_integration_test and "Payout claim accepted administrator without MFA" in ledger_integration_test and "Payout claim accepted administrator with revoked session" in ledger_integration_test and "Payout claim accepted while passenger refund was processing" in ledger_integration_test and "Passenger refund is open or awaiting provider reconciliation" in claim_revalidation,
 "trip payout snapshot rejects null fields and validates commission arithmetic": "gross_fare IS NOT NULL" in snapshot_constraints and "platform_fee IS NOT NULL" in snapshot_constraints and "driver_net IS NOT NULL" in snapshot_constraints and "commission_rate IS NOT NULL" in snapshot_constraints and "platform_fee = round(gross_fare * commission_rate, 2)" in snapshot_constraints and "Null commission rate was accepted" in ledger_integration_test and "Fee inconsistent with commission rate was accepted" in ledger_integration_test,
 "payout claim snapshots the active NGN recipient atomically": "ADD COLUMN IF NOT EXISTS recipient_code_snapshot text" in recipient_snapshot and "FOR UPDATE" in recipient_snapshot and "recipient_code_snapshot=v_recipient.recipient_code" in recipient_snapshot,
 "transfer initiation uses the recipient captured by the claim": "claimed.recipient_code_snapshot" in init and "recipient:payoutRecipientCode" in init,
 "webhook verifies against the original recipient snapshot": "recipient_code_snapshot" in webhook and "tx?.recipient?.recipient_code !== recipientCodeSnapshot" in webhook,
 "manual reconciliation uses the original recipient snapshot without a new transfer": "recipient_code_snapshot" in reconcile_endpoint and "tx?.recipient?.recipient_code!==recipientCodeSnapshot" in reconcile_endpoint and "method:\"POST\"" not in reconcile_endpoint,
 "trip-earnings ledger insert leaves generated net calculation to PostgreSQL": "driver_net numeric(14,2) generated always as (gross_fare-platform_fee) stored" in ledger and "platform_fee,'paystack',p_reference,'success',p_verified_at" in payout_migration and "platform_fee,v_transfer.driver_net,'paystack'" not in payout_migration,
 "driver earnings statement is integration-tested after payout reversal": "\\ir ../migrations/20261223091000_driver_earnings_statement_read_model.sql" in ledger_integration_test and "verified_net_paid" in ledger_integration_test and "reversed_net" in ledger_integration_test and "Driver earnings statement did not separate reversed net" in ledger_integration_test,
 "trip-earnings webhook ledger is tested for generated net, duplicate success and reversal": "\\ir ../migrations/20261223062000_reconcile_trip_earnings_payouts.sql" in ledger_integration_test and "\\ir ../migrations/20261223065000_idempotent_trip_earnings_transfer_webhooks.sql" in ledger_integration_test and "driver_net numeric(14,2) GENERATED ALWAYS AS (gross_fare-platform_fee) STORED" in ledger_integration_test and "Duplicate or stale provider events changed the final payout state" in ledger_integration_test,
 "reversed transfers are excluded from confirmed net payout totals": "verified_net_paid\x27,coalesce(sum(driver_net) filter(where provider_status=\x27success\x27),0)" in statement and "reversed_net\x27,coalesce(sum(driver_net) filter(where provider_status=\x27reversed\x27),0)" in statement,
 "driver earnings UI displays reversed payout amounts separately": "REVERSED (BREAKDOWN)" in app and "totals.reversed_net" in app,
}
failed=[]
for label,ok in checks.items():
 print(("PASS" if ok else "FAIL")+" — "+label)
 if not ok: failed.append(label)
print(f"\n{len(checks)-len(failed)}/{len(checks)} payout safety source checks passed")
sys.exit(bool(failed))
