import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const app=readFileSync("index.html","utf8");
const dispute=readFileSync("supabase/migrations/20261223024500_driver_payment_dispute_intake.sql","utf8").toLowerCase();
const cancellation=readFileSync("supabase/migrations/20261223031000_capture_assigned_driver_cancellation_when_assignment_cleared.sql","utf8").toLowerCase();
const admin=readFileSync("supabase/migrations/20261223025500_admin_mfa_driver_protection_review_workflow.sql","utf8").toLowerCase();
const adminPayment=readFileSync("supabase/migrations/20261223030000_store_driver_payment_resolution_reference.sql","utf8").toLowerCase();
const paidGuard=readFileSync("supabase/migrations/20261223030500_block_paid_dispute_closure_without_payout_ledger.sql","utf8").toLowerCase();
for(const part of ["private.timovo_session_is_active()","b.status='completed'","b.driver_id=v_driver","p_issue_type not in","char_length(btrim(coalesce(p_description,''))) not between 10 and 1500","revoke all on function public.driver_open_payment_dispute","to authenticated"])
 assert.ok(dispute.includes(part),"Missing payment dispute safeguard: "+part);
for(const part of ["old.driver_id is not null","new.cancelled_by","alter column cancelled_by drop not null","revoke all on function public.record_driver_cancellation_review"])
 assert.ok(cancellation.includes(part),"Missing cancellation capture safeguard: "+part);
for(const part of ["coalesce(auth.jwt()->>'aal','aal1')<>'aal2'","public.admin_users","admin_list_driver_cancellation_reviews","admin_review_driver_cancellation","admin_list_driver_payment_disputes"])
 assert.ok(admin.includes(part),"Missing MFA-protected admin review: "+part);
assert.ok(adminPayment.includes("admin_review_driver_payment_dispute"),"Missing MFA-protected payment dispute review function.");
assert.ok(paidGuard.includes("driver-paid closure is unavailable until timovo has a verified payout record"),"Disputes cannot be marked paid without a verified payout ledger.");
assert.ok(app.includes('db.rpc("driver_open_payment_dispute"'),"Driver completed-trip screen must submit disputes through the guarded RPC.");
assert.ok(app.includes("Report a payment issue"),"Driver must have a visible payment issue action.");
assert.ok(app.includes('db.rpc("admin_review_driver_cancellation"'),"Admin cancellation review must use the MFA-checked RPC.");
assert.ok(app.includes('db.rpc("admin_review_driver_payment_dispute"'),"Admin payment review must use the MFA-checked RPC.");
assert.ok(!app.includes('from("driver_cancellation_reviews").update'),"Admin cancellation changes must not bypass RPC.");
assert.ok(!app.includes('from("driver_payment_disputes").update'),"Admin payment changes must not bypass RPC.");
assert.ok(app.includes('id="driverCancellationReviewPanel"'),"Drivers need their own cancellation review history.");
console.log("Driver cancellation and payment protection contract tests passed.");

const actorMigration=readFileSync("supabase/migrations/20261223031500_classify_driver_cancellation_actor.sql","utf8").toLowerCase();
assert.ok(actorMigration.includes("new.cancelled_by=old.driver_id"),"Cancellation actor must be classified as the previously assigned driver.");
assert.ok(actorMigration.includes("new.cancelled_by=old.customer_id"),"Cancellation actor must be classified as the passenger when matched.");
assert.ok(actorMigration.includes("'admin_or_system'"),"Other actor IDs must be classified without assuming driver or passenger fault.");
assert.ok(app.includes('cancelled_by_role'),"Driver and admin cancellation views must display actor classification.");

const actorNormalize=readFileSync("supabase/migrations/20261223032000_normalize_driver_cancellation_actor_classification.sql","utf8").toLowerCase();
assert.ok(actorNormalize.includes("update public.driver_cancellation_reviews set cancelled_by_role='unknown'"),"Existing missing actor values must be normalized.");
assert.ok(actorNormalize.includes("alter column cancelled_by_role set not null"),"Cancellation actor classification must be non-null.");
assert.ok(actorNormalize.includes("'admin_or_system'"),"Admin/system cancellations must be a valid recorded actor type.");

assert.ok(app.includes('id="driverDisputePanel"'),"Drivers need a collapsed payment dispute history.");
assert.ok(app.includes('async function loadDriverDisputes()'),"Dispute history must load on demand.");
assert.ok(app.includes('loadId===latestDriverDisputeLoad'),"Stale dispute responses must be discarded.");
assert.ok(app.includes('latestDriverDisputeLoad++;'),"Account cleanup must invalidate dispute requests.");
assert.ok(app.includes('A review status is not confirmation of a payout.'),"Review status must not imply settlement.");

const compensation=readFileSync("supabase/migrations/20261223040000_driver_cancellation_compensation_ledger.sql","utf8").toLowerCase();
const compensationFix=readFileSync("supabase/migrations/20261223040500_fix_declined_compensation_amount.sql","utf8").toLowerCase();
const compensationAdmin=readFileSync("supabase/migrations/20261223041000_admin_list_cancellation_compensations.sql","utf8").toLowerCase();
for(const part of ["create table if not exists public.driver_cancellation_compensations","unique references public.driver_cancellation_reviews","administrator mfa required","decision_status='approved'","only verified payment webhook may record compensation","to service_role"])
 assert.ok(compensation.includes(part),"Missing cancellation compensation ledger safeguard: "+part);
assert.ok(compensationFix.includes("decision_status='declined' and amount is null"),"Declined decisions must not create a fake amount.");
assert.ok(compensationFix.includes("v_review.driver_id,null,'declined'"),"Declined decisions must store a null amount rather than a placeholder.");
assert.ok(!compensationFix.includes("v_review.driver_id,1,'declined'"),"Declined decisions must never store a fake NGN 1 amount.");
assert.ok(compensationFix.includes("alter column amount drop not null"),"The compensation ledger must permit an absent amount for declined decisions.");
assert.ok(compensationAdmin.includes("coalesce(auth.jwt()->>'aal','aal1')<>'aal2'"),"Admin compensation history must require MFA.");
assert.ok(compensationAdmin.includes("admin_list_driver_cancellation_compensations"),"Admin compensation history RPC is missing.");
assert.ok(app.includes('db.rpc("admin_decide_driver_cancellation_compensation"'),"Admin dashboard must save audited compensation decisions.");
assert.ok(app.includes('db.rpc("admin_list_driver_cancellation_compensations"'),"Admin dashboard must display compensation ledger.");
assert.ok(app.includes('from("driver_cancellation_compensations")'),"Drivers must see their own compensation status.");
assert.ok(app.includes("Approve compensation"),"Admin dashboard must expose the compensation decision.");
assert.ok(app.includes("Approval is not payment"),"Admin UI must distinguish approval from successful payout.");

const transferMigration=readFileSync("supabase/migrations/20261223043000_driver_payout_transfer_tracking.sql","utf8").toLowerCase();
const transferWebhook=readFileSync("supabase/functions/paystack-webhook/index.ts","utf8");
for(const part of ["create table if not exists public.driver_payout_transfers","unique","admin_prepare_cancellation_compensation_transfer","record_paystack_driver_transfer_event","verified paystack webhook required","to service_role"])
 assert.ok(transferMigration.includes(part),"Missing driver transfer safeguard: "+part);
for(const part of ['"transfer.success": "success"','"transfer.failed": "failed"','"transfer.reversed": "reversed"','/transfer/verify/','tx?.reference !== reference','Number(tx?.amount) !== Number(transfer.amount_kobo)','record_paystack_driver_transfer_event'])
 assert.ok(transferWebhook.includes(part),"Missing Paystack transfer webhook validation: "+part);

const reversalMigration=readFileSync("supabase/migrations/20261223043500_reconcile_reversed_driver_transfers.sql","utf8").toLowerCase();
assert.ok(reversalMigration.includes("p_status='reversed' and v_transfer.purpose='cancellation_compensation'"),"Reversed compensation transfers must be reconciled.");
assert.ok(reversalMigration.includes("decision_status='approved'"),"A reversed payout must no longer be marked paid.");

assert.ok(app.includes('admin_list_driver_payout_transfers'),"Admin Control Tower must load the payout transfer queue.");
assert.ok(app.includes("Prepare transfer reference (does not send money)"),"Admin UI must not imply preparing a transfer sends money.");
assert.ok(app.includes("No funds have been sent."),"Transfer preparation must be distinguished from payment.");

const recipientMigration=readFileSync("supabase/migrations/20261223045000_driver_payout_recipient_onboarding.sql","utf8").toLowerCase();
const claimMigration=readFileSync("supabase/migrations/20261223045500_driver_payout_transfer_initiation_claim.sql","utf8").toLowerCase();
const recipientFn=readFileSync("supabase/functions/driver-payout-account/index.ts","utf8");
const recipientSnapshotMigration=readFileSync("supabase/migrations/20261229130000_snapshot_payout_recipient_for_transfer_reconciliation.sql","utf8").toLowerCase();
const initiateFn=readFileSync("supabase/functions/admin-initiate-driver-payout/index.ts","utf8");
for(const part of ["driver_payout_recipients","recipient_code text not null unique","account_number_last4","store_paystack_driver_recipient","to service_role"])
 assert.ok(recipientMigration.includes(part),"Missing payout recipient safeguard: "+part);
for(const part of ["admin_claim_driver_payout_transfer","status='initiating'","administrator mfa required","status in ('prepared'"])
 assert.ok(claimMigration.includes(part),"Missing transfer initiation claim safeguard: "+part);
for(const part of ['"banks","resolve","register"','/bank/resolve','/transferrecipient','confirmaccountname','confirmed!==true','account_number_last4','only approved drivers','timovo_validate_active_session'])
 assert.ok(recipientFn.toLowerCase().includes(part),"Missing driver payout onboarding safeguard: "+part);
for(const part of ['admin_claim_driver_payout_transfer','/transfer"','source:"balance"','recipient_code_snapshot','recipient:payoutRecipientCode','/transfer/verify/','tx?.reference!==transfer.reference','tx?.recipient?.recipient_code!==payoutRecipientCode','status:"initiating"','no transfer was initiated'])
 assert.ok(initiateFn.toLowerCase().includes(part.toLowerCase()),"Missing admin transfer initiation safeguard: "+part);
for(const part of ["driverPayoutAccountPanel","driver-payout-account","driverPayoutConfirmName","admin-initiate-driver-payout","window.confirm"])
 assert.ok(app.includes(part),"Missing payout dashboard control: "+part);

const payoutReadLock=readFileSync("supabase/migrations/20261223050000_require_mfa_rpc_for_admin_payout_reads.sql","utf8").toLowerCase();
assert.ok(payoutReadLock.includes("drop policy if exists admin_reads_payout_transfers"),"Admin transfer reads must use MFA-protected RPCs.");
assert.ok(payoutReadLock.includes("drop policy if exists admin_reads_payout_recipients"),"Admin bank-recipient reads must not bypass MFA.");
assert.ok(!recipientMigration.toLowerCase().includes("account_number text"),"Do not store full bank account numbers in TIMOVO.");
assert.ok(recipientFn.includes("accountNumberLast4")&&recipientFn.includes("account.slice(-4)"),"Only masked bank account details should be returned to the client.");

const finalizeFn=readFileSync("supabase/functions/admin-finalize-driver-payout/index.ts","utf8");
for(const part of ["admin_list_driver_payout_transfers","transfer/finalize_transfer","transfer/verify/","tx?.reference!==row.reference","recipient_code_snapshot","tx?.recipient?.recipient_code!==recipientCodeSnapshot","record_paystack_driver_transfer_event"])
 assert.ok(finalizeFn.includes(part),"Missing OTP payout safeguard: "+part);
assert.ok(finalizeFn.includes("recipient_code_snapshot")&&finalizeFn.includes("tx?.recipient?.recipient_code!==recipientCodeSnapshot"),"OTP finalization must verify the original recipient snapshot.");
assert.ok(app.includes("admin-finalize-driver-payout"),"Admin dashboard must provide OTP transfer approval.");

const paystackWebhook=readFileSync("supabase/functions/paystack-webhook/index.ts","utf8");
assert.ok(paystackWebhook.includes('recipient_code_snapshot')&&paystackWebhook.includes('tx?.recipient?.recipient_code !== recipientCodeSnapshot'),"Paystack webhook must verify the original recipient snapshot.");
assert.ok(recipientSnapshotMigration.includes('recipient_code_snapshot')&&recipientSnapshotMigration.includes('for update'),"Payout claim must atomically snapshot the original recipient.");
assert.ok(paystackWebhook.includes('signal: AbortSignal.timeout(10000)'),"Paystack webhook verification must have a timeout.");

const tripEarningsMigration=readFileSync("supabase/migrations/20261223061000_secure_trip_earnings_payout_preparation.sql","utf8").toLowerCase();
for(const part of [
 "payment_attempt_id uuid references public.trip_payment_attempts",
 "fare_quote_id uuid references private.fairfare_quotes",
 "create unique index if not exists driver_payout_transfers_trip_earnings_booking_uidx",
 "create unique index if not exists driver_payout_transfers_payment_attempt_uidx",
 "public.admin_prepare_trip_earnings_payout",
 "coalesce(auth.jwt()->>'aal','aal1')<>'aal2'",
 "v_booking.status<>'completed'",
 "v_booking.trip_completed_at is null",
 "o.status='accepted'",
 "q.consumed_offer_id=v_offer.id",
 "p.status='succeeded'",
 "v_payment.amount_refunded<>0",
 "v_payment.paid_at is null",
 "v_payment.provider_reference",
 "v_payment.amount<>v_booking.agreed_fare",
 "r.status='active'",
 "v_net<v_quote.required_driver_net",
 "round(v_net*100)::bigint",
 "revoke all on function public.admin_prepare_trip_earnings_payout"
]) assert.ok(tripEarningsMigration.includes(part),"Missing trip-earnings payout safeguard: "+part);

const tripEarningsReconcile=readFileSync("supabase/migrations/20261223062000_reconcile_trip_earnings_payouts.sql","utf8").toLowerCase();
for(const part of [
 "create table if not exists public.driver_payout_reversals",
 "alter table public.driver_payout_ledger",
 "check (provider_status in ('success','reversed'))",
 "revoke all on public.driver_payout_reversals from public,anon,authenticated",
 "coalesce(auth.role(),'')<>'service_role'",
 "v_transfer.purpose='trip_earnings'",
 "v_booking.status<>'completed'",
 "v_payment.status<>'succeeded'",
 "v_payment.amount_refunded<>0",
 "v_transfer.amount_kobo<>round(v_transfer.driver_net*100)::bigint",
 "insert into public.driver_payout_ledger",
 "set provider_status='reversed'",
 "insert into public.driver_payout_reversals",
 "revoke all on function public.record_paystack_driver_transfer_event"
]) assert.ok(tripEarningsReconcile.includes(part),"Missing verified payout reconciliation safeguard: "+part);

const tripEarningsCandidates=readFileSync("supabase/migrations/20261223064000_admin_trip_earnings_payout_candidates.sql","utf8").toLowerCase();
for(const part of [
 "public.admin_list_trip_earnings_payout_candidates",
 "coalesce(auth.jwt()->>'aal','aal1')<>'aal2'",
 "b.status='completed'",
 "q.consumed_offer_id=o.id",
 "p.status='succeeded'",
 "p.amount_refunded=0",
 "r.status='active'",
 "t.purpose='trip_earnings'",
 "l.booking_id=b.id"
]) assert.ok(tripEarningsCandidates.includes(part),"Missing eligible earnings queue safeguard: "+part);

const tripEarningsIdempotency=readFileSync("supabase/migrations/20261223065000_idempotent_trip_earnings_transfer_webhooks.sql","utf8").toLowerCase();
assert.ok(tripEarningsIdempotency.includes("l.provider_reference=p_reference and l.provider_status='success'"),"Successful earnings webhook must be idempotent");
assert.ok(tripEarningsIdempotency.includes("where r.transfer_reference=p_reference"),"Reversal webhook must be idempotent");

const payoutInitiation=readFileSync("supabase/functions/admin-initiate-driver-payout/index.ts","utf8");
for(const part of [
 'transfer.purpose==="trip_earnings"',
 'transfer.payment_attempt_id',
 'transfer.fare_quote_id',
 'booking.status!=="completed"',
 'payment.status!=="succeeded"',
 'Number(payment.amount_refunded)!==0',
 'recipient.status!=="active"',
 'TIMOVO verified driver trip earnings'
]) assert.ok(payoutInitiation.includes(part),"Missing trip-earnings initiation safeguard: "+part);

const appHtml=readFileSync("index.html","utf8");
for(const part of [
 'admin_list_trip_earnings_payout_candidates',
 'admin_prepare_trip_earnings_payout',
 'adminTripEarningsCandidateRows',
 'Cash trips are deliberately excluded'
]) assert.ok(appHtml.includes(part),"Missing admin earnings payout queue UI: "+part);

const completedHistory=app.slice(app.indexOf("async function loadDriverCompletedTrips(){"));
assert.ok(completedHistory.includes("if(!paymentDisputeByBooking.has(row.booking_id))paymentDisputeByBooking.set(row.booking_id,row)"),"Completed-trip history must retain the newest dispute per booking.");
assert.ok(completedHistory.includes("const currentPaymentDispute=paymentDisputeByBooking.get(trip.id)"),"Completed trips must show the existing payment dispute.");
assert.ok(completedHistory.includes("const activeDispute=!!currentPaymentDispute&&[\"open\",\"investigating\",\"needs_information\"].includes(currentPaymentDispute.status)"),"Active dispute states must be recognized before offering another report.");
assert.ok(completedHistory.includes('disputeToggle.disabled=activeDispute'),"Drivers must not be prompted to open a duplicate active dispute.");
assert.ok(completedHistory.includes("Payment issue: under review"),"Drivers must see clear investigation status.");
assert.ok(completedHistory.includes("Payment issue: TIMOVO needs more information"),"Drivers must see when more information is required.");
console.log("Existing dispute visibility and duplicate-report prevention checks passed.");

const duplicateGuard=readFileSync("supabase/migrations/20270101000300_prevent_duplicate_active_driver_payment_disputes.sql","utf8").toLowerCase();
for(const part of [
 "create unique index if not exists driver_payment_disputes_one_active_per_booking_driver_idx",
 "where status in ('open', 'investigating', 'needs_information')",
 "group by booking_id, driver_id",
 "having count(*) > 1",
 "for update",
 "when unique_violation",
 "an active payment dispute already exists for this trip"
]) assert.ok(duplicateGuard.includes(part),"Missing database duplicate-dispute safeguard: "+part);
const duplicateGuardRpc=duplicateGuard.slice(duplicateGuard.indexOf("create or replace function"));
assert.ok(duplicateGuardRpc.indexOf("for update") < duplicateGuardRpc.indexOf("if exists ("),"Driver dispute RPC must lock the completed booking before checking active disputes.");
console.log("Database-level active driver payment dispute concurrency safeguards passed.");
