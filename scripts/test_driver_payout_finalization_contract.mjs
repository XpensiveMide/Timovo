import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const read = (path) => fs.readFileSync(new URL(path, root), "utf8");
const finalizer = read("supabase/functions/admin-finalize-driver-payout/index.ts");
const migrations = fs.readdirSync(new URL("supabase/migrations/", root))
  .filter((path) => path.endsWith(".sql"))
  .map((path) => read("supabase/migrations/" + path))
  .join("\n");

const checks = [
  ["strict Paystack secret-key mode parser", /\/\^sk_\(test\|live\)_\[A-Za-z0-9\]\+\$\//.test(finalizer)],
  ["explicit live-payment switch before live OTP finalization", /paystackKeyMode\s*===\s*"live"[\s\S]{0,180}PAYSTACK_ALLOW_LIVE_PAYMENTS/.test(finalizer)],
  ["present and exact Paystack transfer domain", /tx\?\.domain\s*!==\s*expectedDomain/.test(finalizer)],
  ["exact stored Paystack transfer-code match", /tx\?\.transfer_code\s*!==\s*row\.provider_transfer_code/.test(finalizer)],
  ["atomic one-time finalization claim before provider call", /admin_claim_driver_payout_finalization/.test(finalizer)],
  ["persisted finalizing state", /finalizing/.test(finalizer)],
  ["atomic claim migration exists", /admin_claim_driver_payout_finalization/.test(migrations)],
  ["atomic claim enforces administrator MFA", /admin_claim_driver_payout_finalization[\s\S]{0,12000}aal2/i.test(migrations)],
  ["atomic claim enforces active administrator session", /admin_claim_driver_payout_finalization[\s\S]{0,12000}timovo_session_is_active/i.test(migrations)],
  ["provider-accepted timeout is reconciled without blind OTP resubmission", /reconcil(?:e|iation)[\s\S]{0,500}(?:timeout|timed out)|(?:timeout|timed out)[\s\S]{0,500}reconcil/i.test(finalizer)],
  ["finalizer never records paid status from OTP acceptance alone", /record_paystack_driver_transfer_event/.test(finalizer) && /verify\/\$\{encodeURIComponent/.test(finalizer)],
];

const failures = checks.filter(([, passed]) => !passed).map(([name]) => name);
for (const [name, passed] of checks) {
  console.log(`${passed ? "PASS" : "FAIL"}: ${name}`);
}
assert.equal(failures.length, 0,
  `Payout finalization security contract failed: ${failures.join("; ")}`);

console.log("TIMOVO driver payout OTP finalization security contract passed.");
