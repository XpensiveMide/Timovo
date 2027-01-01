import fs from "node:fs";
import assert from "node:assert/strict";

const read = (path) => fs.readFileSync(new URL(path, import.meta.url), "utf8");
const checkout = read("../supabase/functions/trip-payment-checkout/index.ts");
const status = read("../supabase/functions/trip-payment-status/index.ts");
const webhook = read("../supabase/functions/paystack-webhook/index.ts");
const webhookHelpers = read("../supabase/functions/paystack-webhook/helpers.ts");
const refundEdge = read("../supabase/functions/admin-submit-trip-refund/index.ts");
const app = read("../index.html");
const migrationsDir = new URL("../supabase/migrations/", import.meta.url);
const migrations = fs.readdirSync(migrationsDir)
  .filter((name) => name.endsWith(".sql"))
  .map((name) => fs.readFileSync(new URL(name, migrationsDir), "utf8"))
  .join("\n");

// Checkout must be owned by the signed-in passenger and tied to an accepted trip.
assert.match(checkout, /timovo_validate_active_session/);
assert.match(checkout, /booking\.customer_id !== userData\.user\.id/);
assert.match(checkout, /booking\.status !== "accepted"/);
assert.match(checkout, /booking\.currency !== "NGN"/);

// A retry resumes an existing checkout or refuses to create another while its
// outcome is unknown. Age alone must never release a pending Paystack attempt.
assert.match(checkout, /existingPending\?\.checkout_url/);
assert.match(checkout, /Never expire a pending payment locally based only on age/);
assert.match(checkout, /A payment attempt is already being prepared/);
assert.match(checkout, /No second checkout was started/);
assert.match(checkout, /Idempotency-Key/);
assert.match(checkout, /trip_payment_attempts_one_open_paystack_per_booking|recovered/);

// Network timeouts and provider 5xx responses are ambiguous, not proof of failure.
assert.match(checkout, /definitiveRejection = response\.status >= 400 && response\.status < 500/);
assert.match(checkout, /A timeout, 5xx, or malformed response may hide a successful/);
assert.match(checkout, /Do not try to pay again yet/);

// Client return verification validates the exact payment and only closes an
// attempt on a definitive provider failure.
assert.match(status, /tx\?\.reference !== reference/);
assert.match(status, /tx\?\.currency !== attempt\.currency/);
assert.match(status, /Number\(tx\?\.amount\) !== expectedKobo/);
assert.match(status, /metadata\?\.booking_id/);
assert.match(status, /definitivePaystackFailure/);
assert.match(status, /record_verified_paystack_success/);
assert.match(status, /Do not pay again/);

assert.match(status, /attempt\.status === "failed" \|\| attempt\.status === "cancelled"/);
assert.match(status, /return reply\(\{ status: attempt\.status, reference \}, 200, origin\)/);
// A delayed success webhook may recover a locally failed attempt, but only
// after a fresh Paystack verification of reference, amount, currency and booking.
assert.match(webhook, /\["pending", "failed"\]\.includes\(attempt\.status\)/);
assert.match(webhook, /tx\?\.status !== "success"/);
assert.match(webhook, /tx\?\.reference !== reference/);
assert.match(webhook, /Number\(tx\?\.amount\) !== expectedKobo/);
assert.match(webhook, /metadata\?\.booking_id/);
assert.match(webhook, /record_verified_paystack_success/);
assert.match(webhook, /import\s*\{[^}]*verifyPaystackSignature[^}]*\}\s*from\s*["']\.\/helpers\.ts["']/s);
assert.match(webhook, /verifyPaystackSignature\(raw, req\.headers, webhookSecret, secretKey\)/);
assert.match(webhookHelpers, /headers\.get\(["']Paystack-Signature["']\)/);
assert.match(webhookHelpers, /Math\.abs\(nowSeconds - ts\) > 300/);
assert.match(webhookHelpers, /constantTimeEqual\(expected, sig\.toLowerCase\(\)\)/);
assert.match(webhookHelpers, /if \(!webhookSecret\) return false/);

// Passenger-facing return messaging distinguishes final, pending and unknown states.
const returnFlow = app.slice(app.indexOf("async function verifyReturnedPayment(){"), app.indexOf("async function start(){", app.indexOf("async function verifyReturnedPayment(){")));
assert.ok(returnFlow.length > 0, "payment return handler must exist");
for (const state of ["succeeded", "partially_refunded", "refunded", "failed", "abandoned", "cancelled"]) {
  assert.ok(returnFlow.includes('state==="' + state + '"'), "missing explicit UI handling for " + state);
}
assert.match(returnFlow, /still pending or processing/);
assert.match(returnFlow, /Do not pay again/);
assert.match(returnFlow, /cleanPaymentReturnUrl/);
assert.match(returnFlow, /paymentUserId/);
assert.match(returnFlow, /loadBookings/);

// Passenger booking history must show online payment state and refund-request
// state separately, and must never imply that passenger payment equals driver payout.
const passengerHistoryStart = app.indexOf('const paymentLine=document.createElement("section")');
const passengerHistoryEnd = app.indexOf('div.appendChild(paymentLine);', passengerHistoryStart);
assert.ok(passengerHistoryStart >= 0 && passengerHistoryEnd > passengerHistoryStart, "passenger payment history panel must exist");
const passengerHistory = app.slice(passengerHistoryStart, passengerHistoryEnd + 40);
for (const state of ["succeeded", "partially_refunded", "refunded", "created", "pending", "failed", "cancelled", "abandoned", "reversed"]) {
  assert.ok(passengerHistory.includes(state), "passenger history missing payment state " + state);
}
assert.match(passengerHistory, /Passenger payment record only; it does not confirm driver payout/);
assert.match(passengerHistory, /No online payment attempt is recorded/);
assert.match(passengerHistory, /Cash collection and driver payout are not confirmed/);
assert.match(passengerHistory, /Refund request:/);

// Driver earnings remain sourced from the verified earnings RPC, not passenger
// checkout attempts or gross agreed-fare activity totals.
const driverHistoryStart = app.indexOf('async function loadDriverCompletedTrips(){');
const driverHistoryEnd = app.indexOf('async function ', driverHistoryStart + 40);
assert.ok(driverHistoryStart >= 0 && driverHistoryEnd > driverHistoryStart, "driver completed-trip history must exist");
const driverHistory = app.slice(driverHistoryStart, driverHistoryEnd);
assert.match(driverHistory, /driver_get_my_earnings_statement/);
assert.match(driverHistory, /Only Paystack-verified successful transfers count as paid earnings/);
assert.match(driverHistory, /NET PAYOUTS CONFIRMED/);
assert.match(driverHistory, /This is an activity summary, not a payout statement/);
assert.match(driverHistory, /driver_get_my_completed_trip_payment_statuses/);
assert.doesNotMatch(driverHistory, /trip_payment_attempts/);

// Database uniqueness and reconciliation are required safety boundaries.
assert.match(migrations, /trip_payment_attempts_one_open_paystack_per_booking/);
assert.match(migrations, /record_verified_paystack_success/);

// Cross-flow lock-order regression: both paths serialize on the booking before
// locking the payment, and payout claim locks existing refunds before checking.
const claim = read("../supabase/migrations/20261229160000_revalidate_payout_before_transfer_claim.sql");
const refundQueue = read("../supabase/migrations/20261214160000_queue_refund_for_payment_after_cancellation.sql");
const bookingLock = (sql) => sql.search(/from public\.bookings[\s\S]*?for update/i);
const claimPaymentLock = claim.search(/from public\.trip_payment_attempts p[\s\S]*?for update/i);
const refundPaymentLock = refundQueue.search(/from public\.trip_payment_attempts\s+where id = v_attempt\.id[\s\S]*?for update/i);
assert.ok(bookingLock(claim) >= 0 && bookingLock(claim) < claimPaymentLock);
assert.ok(bookingLock(refundQueue) >= 0 && bookingLock(refundQueue) < refundPaymentLock);
assert.match(claim, /FROM public\.trip_refund_requests r[\s\S]*?FOR UPDATE;[\s\S]*?IF EXISTS/i);

const refundRpcMigration = read("../supabase/migrations/20261229170000_require_active_session_for_refund_rpcs.sql");
assert.match(refundRpcMigration, /profiles p WHERE p.id=v_user AND p.role='customer'/i);
assert.match(refundRpcMigration, /status IN \('succeeded','partially_refunded'\)[\s\S]*amount>amount_refunded[\s\S]*ORDER BY created_at DESC[\s\S]*LIMIT 1[\s\S]*FOR UPDATE/i);
assert.doesNotMatch(refundRpcMigration, /ORDER BY created_at DESC LIMIT 1 FOR UPDATE;[\s\S]*v_payment.status NOT IN/i);

const refundClaim = read("../supabase/migrations/20261229180000_serialize_refund_submission_with_payout_claim.sql");
const refundBookingLock = refundClaim.search(/from public\.bookings[\s\S]*?for update/i);
const refundAttemptLock = refundClaim.search(/from public\.trip_payment_attempts[\s\S]*?for update/i);
const refundRequestLock = refundClaim.search(/from public\.trip_refund_requests\s+where id=p_request_id for update/i);
assert.ok(refundBookingLock >= 0 && refundBookingLock < refundAttemptLock && refundAttemptLock < refundRequestLock);
assert.match(refundClaim, /timovo_session_is_active/);
assert.match(refundClaim, /v_request\.payment_attempt_id IS DISTINCT FROM v_initial\.payment_attempt_id/);
assert.match(refundEdge, /\["approved", "processing", "pending", "needs_attention", "processed"\]/);
assert.equal((refundEdge.match(/\.in\("status", \["processing", "pending", "needs_attention"\]\)/g) || []).length, 3,
  "all lookup-only refund persistence paths must include pending requests");
assert.match(refundEdge, /claim\.action === "reconcile"/);
assert.match(refundEdge, /claim\.request_status === "processed"/);
console.log("TIMOVO passenger payment recovery and duplicate-charge safeguards passed.");
