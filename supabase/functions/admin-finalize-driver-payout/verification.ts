import { matchesPaystackTransferIdentity } from "../_shared/paystack-transfer-identity.ts";
import type { PaystackKeyMode } from "../_shared/paystack-mode.ts";

/** Strictly bind an OTP-finalization verification response to the prepared transfer. */
export function validateFinalizedPaystackTransfer(
  verified: unknown,
  expected: {
    reference: string;
    amountKobo: number;
    recipientCode: string;
    transferCode: string;
    keyMode: PaystackKeyMode;
  },
): boolean {
  if (!matchesPaystackTransferIdentity(verified, expected)) return false;
  const envelope = verified as Record<string, unknown>;
  const tx = envelope.data as Record<string, unknown>;
  return ["pending", "success", "failed", "reversed"].includes(
    String(tx.status ?? "").toLowerCase(),
  );
}
