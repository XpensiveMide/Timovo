import { validatePaystackTransferVerification } from "./transfer_helpers.ts";

const expected = { reference: "TIMOVO-TRANSFER-1", amountKobo: 125000, recipientCode: "RCP_test123", keyMode: "test" as const };
const initiated = { status: true, data: { transfer_code: "TRF_test123" } };
const verified = { status: true, data: {
  reference: expected.reference, amount: expected.amountKobo, currency: "NGN",
  recipient: { recipient_code: expected.recipientCode }, domain: "test", transfer_code: "TRF_test123",
} };

Deno.test("accepts only a complete exact Paystack transfer verification", () => {
  if (!validatePaystackTransferVerification(initiated, verified, expected)) throw new Error("Exact verified transfer rejected");
});

Deno.test("rejects missing or mismatched provider domain", () => {
  for (const domain of [undefined, "live"]) {
    const data = { ...verified.data, ...(domain ? { domain } : {}) };
    if (validatePaystackTransferVerification(initiated, { status: true, data }, expected)) throw new Error("Missing or wrong domain accepted");
  }
});

Deno.test("rejects absent or mismatched provider transfer code", () => {
  if (validatePaystackTransferVerification({ status: true, data: {} }, verified, expected)) throw new Error("Missing initiation transfer code accepted");
  if (validatePaystackTransferVerification(initiated, { status: true, data: { ...verified.data, transfer_code: "TRF_other" } }, expected)) throw new Error("Mismatched transfer code accepted");
  if (validatePaystackTransferVerification(initiated, { status: true, data: { ...verified.data, transfer_code: undefined } }, expected)) throw new Error("Missing verified transfer code accepted");
});

Deno.test("rejects mismatched reference, amount, currency and recipient", () => {
  const mutations = [
    { reference: "OTHER" },
    { amount: expected.amountKobo + 1 },
    { currency: "USD" },
    { recipient: { recipient_code: "RCP_other" } },
  ];
  for (const patch of mutations) {
    if (validatePaystackTransferVerification(initiated, { status: true, data: { ...verified.data, ...patch } }, expected)) throw new Error("Mismatched provider transfer accepted");
  }
});
