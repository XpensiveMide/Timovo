import { matchesPaystackTransferIdentity } from "../_shared/paystack-transfer-identity.ts";
import type { PaystackKeyMode } from "../_shared/paystack-mode.ts";

export function validatePaystackTransferVerification(
  initiated: unknown,
  verified: unknown,
  expected: { reference: string; amountKobo: number; recipientCode: string; keyMode: PaystackKeyMode },
): boolean {
  if (!initiated || typeof initiated !== "object") return false;
  const envelope = initiated as Record<string, unknown>;
  if (envelope.status !== true || !envelope.data || typeof envelope.data !== "object") return false;
  const submitted = envelope.data as Record<string, unknown>;
  const code = submitted.transfer_code;
  if (typeof code !== "string" || !code.trim()) return false;
  return matchesPaystackTransferIdentity(verified, { ...expected, transferCode: code });
}
