import { validateFinalizedPaystackTransfer } from "./verification.ts";

const expected = {
  reference: "TIMOVO-FINALIZE-1",
  amountKobo: 125000,
  recipientCode: "RCP_test123",
  transferCode: "TRF_test123",
  keyMode: "test" as const,
};
const tx = {
  reference: expected.reference,
  amount: expected.amountKobo,
  currency: "NGN",
  recipient: { recipient_code: expected.recipientCode },
  transfer_code: expected.transferCode,
  domain: "test",
  status: "success",
};
const envelope = (patch: Record<string, unknown> = {}) => ({
  status: true, data: { ...tx, ...patch },
});

Deno.test("accepts only exact, fully verified OTP-finalized transfer identity", () => {
  if (!validateFinalizedPaystackTransfer(envelope(), expected)) {
    throw new Error("Exact verified OTP-finalized transfer was rejected");
  }
});

Deno.test("rejects missing, wrong, or malformed provider identity fields", () => {
  const cases = [
    { domain: undefined },
    { domain: "live" },
    { transfer_code: undefined },
    { transfer_code: "TRF_other" },
    { reference: "OTHER" },
    { amount: expected.amountKobo + 1 },
    { currency: "USD" },
    { recipient: { recipient_code: "RCP_other" } },
    { status: "otp" },
    { status: "unknown" },
  ];
  for (const patch of cases) {
    if (validateFinalizedPaystackTransfer(envelope(patch), expected)) {
      throw new Error("Incomplete or mismatched provider verification was accepted");
    }
  }
});

Deno.test("rejects incomplete provider envelopes and unsafe expected amounts", () => {
  for (const response of [null, {}, { status: false, data: tx }, { status: true, data: null }]) {
    if (validateFinalizedPaystackTransfer(response, expected)) {
      throw new Error("Incomplete provider envelope was accepted");
    }
  }
  if (validateFinalizedPaystackTransfer(envelope(), { ...expected, amountKobo: 1.5 })) {
    throw new Error("Non-integer amount was accepted");
  }
});
