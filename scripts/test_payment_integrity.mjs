import fs from "node:fs";
import assert from "node:assert/strict";
const root=new URL("../",import.meta.url);
const read=(path)=>fs.readFileSync(new URL(path,root),"utf8");
const checkout=read("supabase/functions/trip-payment-checkout/index.ts");
const status=read("supabase/functions/trip-payment-status/index.ts");
const webhook=read("supabase/functions/paystack-webhook/index.ts");
const refund=read("supabase/functions/admin-submit-trip-refund/index.ts");
const refundClaim=read("supabase/migrations/20261225240000_fix_refund_claim_response_contract.sql");
const refundWebhookTransition=read("supabase/migrations/20261225250000_atomic_paystack_refund_webhook_transitions.sql");
const refundWebhookSqlTest=read("supabase/tests/paystack_refund_webhook_transitions_test.sql");
assert.match(refundWebhookTransition,/for update/i,"Refund webhook transition must lock the request row");
assert.match(refundWebhookTransition,/auth\.role\(\).*service_role/s,"Refund webhook transition must be service-role only");
assert.match(refundWebhookTransition,/if not \(p_status=any\(v_allowed\)\) then return 'stale'/i,"Out-of-order refund events must be rejected");
assert.match(refundWebhookTransition,/v_request\.status='processed' then return 'unchanged'/i,"Processed refunds must remain terminal");
assert.match(refundWebhookSqlTest,/processing -> needs_attention/);
assert.match(refundWebhookSqlTest,/processed state must remain terminal/);
assert.match(refundWebhookSqlTest,/authenticated role must not execute refund webhook transition/);


const payout=read("supabase/functions/admin-initiate-driver-payout/index.ts");
const payoutAccount=read("supabase/functions/driver-payout-account/index.ts");
const migrationsDir=new URL("supabase/migrations/",root);
const migrations=fs.readdirSync(migrationsDir).filter(x=>x.endsWith(".sql")).map(x=>read("supabase/migrations/"+x)).join("\n");
assert.match(checkout,/timovo_validate_active_session/);
assert.match(checkout,/booking\.customer_id !== userData\.user\.id/);
assert.match(checkout,/booking\.status !== "accepted"/);
assert.match(checkout,/driver_has_current_license/);
assert.match(checkout,/vehicle_has_current_documents/);
assert.match(checkout,/Idempotency-Key/);
assert.match(checkout,/\^sk_\(test\|live\)_\[A-Za-z0-9\]\+\$/);
assert.match(checkout,/paystackKeyMode === "live"/);
assert.match(checkout,/tx\?\.domain !== expectedDomain/);
assert.match(checkout,/AbortSignal\.timeout\(10000\)/);
assert.match(checkout,/AbortSignal\.timeout\(12000\)/);
assert.match(checkout,/provider_verified_\$\{String\(tx\.status\)\}/);
assert.match(checkout,/Do not try to pay again yet/);
assert.match(status,/\^sk_\(test\|live\)_\[A-Za-z0-9\]\+\$/);
assert.match(status,/paystackKeyMode === "live"/);
assert.match(status,/tx\?\.domain !== expectedDomain/);
assert.match(status,/AbortSignal\.timeout\(10000\)/);
assert.match(status,/tx\?\.reference !== reference/);
assert.match(status,/tx\?\.currency !== attempt\.currency/);
assert.match(status,/Number\(tx\?\.amount\) !== expectedKobo/);
assert.match(status,/metadata\?\.booking_id/);
assert.match(status,/record_verified_paystack_success/);
assert.match(webhook,/Paystack-Signature/);
assert.match(webhook,/x-paystack-signature/);
assert.match(webhook,/constantTimeEqual/);
assert.match(webhook,/Math\.abs\(Date\.now\(\) \/ 1000 - ts\) <= 300/);
assert.match(webhook,/charge\.success/);
assert.match(webhook,/\^sk_\(test\|live\)_\[A-Za-z0-9\]\+\$/);
assert.match(webhook,/paystackKeyMode === "live"/);
assert.equal((webhook.match(/tx\?\.domain !== expectedDomain/g) || []).length,2);
assert.match(webhook,/AbortSignal\.timeout\(10000\)/);
assert.match(webhook,/transfer\.reversed/);
assert.match(webhook,/refund\.processed/);
assert.match(webhook,/String\(data\.id\), true,\s*\["processing", "pending", "needs_attention", "failed"\]/,
  "The webhook matcher must accept the same failed-request recovery state as its query");
assert.match(webhook,/\.in\("status", \["processing", "pending", "needs_attention", "failed"\]\)/,
  "Late verified Paystack success must reconcile locally failed requests when the provider ID was not saved");
assert.match(webhook,/record_paystack_driver_transfer_event/);
assert.match(refund,/admin_claim_trip_refund_submission/);
assert.match(refund,/const paystackKeyMode = \/\^sk_\(test\|live\)_\[A-Za-z0-9\]\+\$\/.exec\(secret\)\?\.\[1\]/,
  "Refund submission must reject malformed Paystack secret keys");
assert.match(refund,/paystackKeyMode === "live" && Deno\.env\.get\("PAYSTACK_ALLOW_LIVE_PAYMENTS"\) !== "true"/,
  "Refund submission must keep live payments explicitly gated");
assert.match(refund,/tx\?\.domain !== paystackKeyMode/,
  "Refund transaction verification must require the exact configured Paystack domain");
assert.match(refund,/findExistingRefund/);
assert.match(refund,/validateRefundMatch/);
assert.match(refund,/fetchAuthoritativeProcessedRefundTotal/);
assert.match(refund,/reconcile_paystack_refund_totals/);
assert.match(refund,/claim\.request_status/);
assert.match(refundClaim,/jsonb_build_object\([\s\S]*?'action',v_action[\s\S]*?'request_status',v_request\.status/i,
  "Refund RPC must return the request_status field consumed by the Edge Function");
assert.match(refundClaim,/if v_request\.status='approved' then[\s\S]*?v_action := 'submit'/i);
assert.match(refundClaim,/elsif v_request\.status in \('processing','needs_attention','processed'\)[\s\S]*?v_action := 'reconcile'/i,
  "Previously claimed or processed refunds must be lookup-only, never resubmitted");
assert.match(refundClaim,/where id=p_request_id and status='approved'[\s\S]*?if not found then raise exception 'Refund claim was already taken'/i);
assert.match(refundClaim,/private\.timovo_session_is_active\(\)/);
assert.match(refundClaim,/coalesce\(auth\.jwt\(\)->>'aal','aal1'\)<>'aal2'/);
assert.match(payout,/admin_claim_driver_payout_transfer/);
assert.match(payout,/PAYSTACK_ALLOW_LIVE_PAYMENTS/);
assert.ok(payout.includes("/^sk_(test|live)_[A-Za-z0-9]+$/.test(paystack)"));
assert.ok(payout.includes("tx?.domain!==expectedDomain"));
assert.ok(payout.includes("provider.data?.domain&&provider.data.domain!==expectedDomain"));
assert.match(payoutAccount,/sk_\(test\|live\)_\[A-Za-z0-9\]/);
assert.match(payoutAccount,/PAYSTACK_ALLOW_LIVE_PAYMENTS/);
assert.match(payoutAccount,/action==="register"&&expectedDomain==="live"/);
assert.match(payoutAccount,/recipient\.data\?\.domain!==expectedDomain/);
assert.match(migrations,/trip_payment_attempts_one_open_paystack_per_booking/);
assert.match(migrations,/record_verified_paystack_success/);
assert.match(migrations,/admin_prepare_trip_earnings_payout/);
assert.match(migrations,/record_paystack_driver_transfer_event/);
assert.match(migrations,/reconcile_paystack_refund_totals/);
assert.match(migrations,/trip_refund_requests_one_open_per_attempt/);
console.log("TIMOVO payment, refund, webhook and payout integrity checks passed.");
