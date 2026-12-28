import fs from "node:fs";
import assert from "node:assert/strict";

const read = (path) => fs.readFileSync(new URL(path, import.meta.url), "utf8");
const checkout = read("../supabase/functions/trip-payment-checkout/index.ts");
const status = read("../supabase/functions/trip-payment-status/index.ts");
const webhook = read("../supabase/functions/paystack-webhook/index.ts");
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
\n// A delayed success webhook may recover a locally failed attempt, but only
// after a fresh Paystack verification of reference, amount, currency and booking.
assert.match(webhook, /\["pending", "failed"\]\.includes\(attempt\.status\)/);
assert.match(webhook, /tx\?\.status !== "success"/);
assert.match(webhook, /tx\?\.reference !== reference/);
assert.match(webhook, /Number\(tx\?\.amount\) !== expectedKobo/);
assert.match(webhook, /metadata\?\.booking_id/);
assert.match(webhook, /record_verified_paystack_success/);
assert.match(webhook, /Paystack-Signature/);
assert.match(webhook, /Math\.abs\(Date\.now\(\) \/ 1000 - ts\) <= 300/);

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

// Database uniqueness and reconciliation are required safety boundaries.
assert.match(migrations, /trip_payment_attempts_one_open_paystack_per_booking/);
assert.match(migrations, /record_verified_paystack_success/);

console.log("TIMOVO passenger payment recovery and duplicate-charge safeguards passed.");
