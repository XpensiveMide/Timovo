import { matchesPaystackTransferIdentity } from "./paystack-transfer-identity.ts";
import type { PaystackKeyMode } from "./paystack-mode.ts";
const expected = { reference: "TM-REF", amountKobo: 120000, recipientCode: "RCP_123", transferCode: "TRF_123", keyMode: "test" as PaystackKeyMode };
const valid = { status: true, data: { reference: expected.reference, amount: expected.amountKobo, currency: "NGN", recipient: { recipient_code: expected.recipientCode }, transfer_code: expected.transferCode, domain: "test" } };
function check(value: unknown, wanted: boolean, label: string, exp = expected) {
  if (matchesPaystackTransferIdentity(value, exp) !== wanted) throw new Error(label);
}
Deno.test("accepts exact provider transfer identity", () => {
  check(valid, true, "test identity");
  check({ ...valid, data: { ...valid.data, domain: "live" } }, true, "live identity", { ...expected, keyMode: "live" });
});
Deno.test("rejects malformed and mismatched provider responses", () => {
  check(null, false, "null");
  check({}, false, "empty");
  check({ ...valid, status: false }, false, "provider status");
  for (const [key, value] of Object.entries({ reference: "other", amount: 120001, currency: "USD", recipient: { recipient_code: "RCP_other" }, transfer_code: "TRF_other", domain: "live" })) {
    check({ ...valid, data: { ...valid.data, [key]: value } }, false, key);
  }
  for (const key of ["reference", "amount", "currency", "recipient", "transfer_code", "domain"]) {
    const data: Record<string, unknown> = { ...valid.data };
    delete data[key];
    check({ ...valid, data }, false, "missing " + key);
  }
  check({ ...valid, data: { ...valid.data, amount: "120000" } }, false, "string amount");
  check({ ...valid, data: { ...valid.data, amount: 120000.5 } }, false, "fractional amount");
  check({ ...valid, data: { ...valid.data, transfer_code: "" } }, false, "empty code");
  check(valid, false, "invalid expected amount", { ...expected, amountKobo: 0 });
});
