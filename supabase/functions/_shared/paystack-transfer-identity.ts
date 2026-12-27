import { paystackDomainMatches, type PaystackKeyMode } from "./paystack-mode.ts";

/** Fail-closed identity check for a provider verification response. */
export function matchesPaystackTransferIdentity(
  response: unknown,
  expected: { reference: string; amountKobo: number; recipientCode: string; transferCode: string; keyMode: PaystackKeyMode },
): boolean {
  if (!response || typeof response !== "object") return false;
  const envelope = response as Record<string, unknown>;
  if (envelope.status !== true || !envelope.data || typeof envelope.data !== "object") return false;
  const tx = envelope.data as Record<string, unknown>;
  const recipient = tx.recipient && typeof tx.recipient === "object" ? tx.recipient as Record<string, unknown> : null;
  return typeof expected.reference === "string" && expected.reference.trim().length > 0
    && typeof expected.recipientCode === "string" && expected.recipientCode.trim().length > 0
    && typeof expected.transferCode === "string" && expected.transferCode.trim().length > 0
    && Number.isSafeInteger(expected.amountKobo) && expected.amountKobo > 0
    && tx.reference === expected.reference
    && typeof tx.amount === "number" && Number.isSafeInteger(tx.amount) && tx.amount === expected.amountKobo
    && tx.currency === "NGN"
    && recipient?.recipient_code === expected.recipientCode
    && tx.transfer_code === expected.transferCode
    && paystackDomainMatches(tx.domain, expected.keyMode);
}
