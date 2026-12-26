import type { PaystackKeyMode } from "../_shared/paystack-mode.ts";

export function validatePaystackTransferVerification(
  initiated: any,
  verified: any,
  expected: { reference: string; amountKobo: number; recipientCode: string; keyMode: PaystackKeyMode },
): boolean {
  const submitted = initiated?.data;
  const tx = verified?.data;
  const submittedCode = String(submitted?.transfer_code ?? "");
  const verifiedCode = String(tx?.transfer_code ?? "");
  return initiated?.status === true
    && verified?.status === true
    && tx?.reference === expected.reference
    && Number(tx?.amount) === expected.amountKobo
    && tx?.currency === "NGN"
    && tx?.recipient?.recipient_code === expected.recipientCode
    && tx?.domain === expected.keyMode
    && submittedCode.length > 0
    && verifiedCode === submittedCode;
}
