import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const read = (path) => fs.readFileSync(new URL(path, root), "utf8");
const finalizer = read("supabase/functions/admin-finalize-driver-payout/index.ts");
const migrations = fs.readdirSync(new URL("supabase/migrations/", root))
  .filter((path) => path.endsWith(".sql"))
  .map((path) => read("supabase/migrations/" + path))
  .join("\n");

// This is deliberately a release-blocking contract. The current finalizer was
// audited as unsafe for live OTP approval; CI must not silently omit it.
assert.match(finalizer, /\/\^sk_\(test\|live\)_\[A-Za-z0-9\]\+\$\//,
  "Payout finalization must strictly parse the Paystack secret-key mode");
assert.match(finalizer, /paystackKeyMode\s*===\s*"live"[\s\S]{0,180}PAYSTACK_ALLOW_LIVE_PAYMENTS/,
  "Live payout finalization must require the explicit live-payment switch");
assert.match(finalizer, /tx\?\.domain\s*!==\s*expectedDomain/,
  "Transfer verification must require a present, exact Paystack domain");
assert.match(finalizer, /tx\?\.transfer_code\s*!==\s*row\.provider_transfer_code/,
  "Verified transfer code must exactly match the stored transfer code");
assert.match(finalizer, /admin_claim_driver_payout_finalization/,
  "OTP finalization must atomically claim the transfer before contacting Paystack");
assert.match(finalizer, /finalizing/,
  "OTP finalization must persist a single-claim finalizing state");
assert.match(migrations, /admin_claim_driver_payout_finalization/,
  "The atomic payout-finalization claim must be implemented in a migration");
assert.match(migrations, /admin_claim_driver_payout_finalization[\s\S]{0,12000}aal2/i,
  "The atomic finalization claim must enforce an MFA-authenticated administrator");
assert.match(migrations, /admin_claim_driver_payout_finalization[\s\S]{0,12000}timovo_session_is_active/i,
  "The atomic finalization claim must enforce the active administrator session");

console.log("TIMOVO driver payout OTP finalization security contract passed.");
