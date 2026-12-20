import { isRefundReconciliationTransactionStatus } from "../paystack-webhook/helpers.ts";

export type VerifiedRefund = Record<string, unknown>;

export type RefundSubmissionClaim = {
  request_id: string;
  payment_reference: string;
  refund_reference: string;
  amount_kobo: number;
  payment_amount_kobo: number;
  currency: string;
  submission_allowed: boolean;
  reconciliation_only?: boolean;
};

/** Find exactly one refund by stable reference and bind it to the original
 * Paystack transaction, amount and currency. Any uncertainty fails closed.
 */
export async function findVerifiedPaystackRefund(
  fetcher: typeof fetch,
  secret: string,
  claim: RefundSubmissionClaim,
): Promise<VerifiedRefund | null> {
  try {
    const lookupUrl = new URL("https://api.paystack.co/refund");
    lookupUrl.searchParams.set("reference", claim.refund_reference);
    const lookupResponse = await fetcher(lookupUrl, {
      headers: { Authorization: `Bearer ${secret}` },
    });
    const lookup = await lookupResponse.json().catch(() => ({}));
    if (!lookupResponse.ok || !lookup?.status || !Array.isArray(lookup?.data)) return null;
    const matches = lookup.data.filter((item: any) =>
      String(item?.reference ?? "") === claim.refund_reference
    );
    if (matches.length !== 1) return null;
    const existing = matches[0];

    const txResponse = await fetcher(
      `https://api.paystack.co/transaction/verify/${encodeURIComponent(claim.payment_reference)}`,
      { headers: { Authorization: `Bearer ${secret}` } },
    );
    const txResult = await txResponse.json().catch(() => ({}));
    const tx = txResult?.data;
    const refundTxId = typeof existing.transaction === "object"
      ? existing.transaction?.id
      : existing.transaction;

    if (!txResponse.ok || !txResult?.status ||
      tx?.reference !== claim.payment_reference ||
      tx?.currency !== claim.currency ||
      Number(tx?.amount) !== claim.payment_amount_kobo ||
      !isRefundReconciliationTransactionStatus(tx?.status) ||
      !Number.isSafeInteger(Number(tx?.id)) ||
      String(refundTxId) !== String(tx.id) ||
      existing.currency !== claim.currency ||
      Number(existing.amount) !== claim.amount_kobo ||
      String(existing.reference ?? "") !== claim.refund_reference ||
      !["pending", "processing", "processed", "failed"].includes(
        String(existing.status ?? "").toLowerCase(),
      )) return null;

    return existing as VerifiedRefund;
  } catch {
    return null;
  }
}

/** The database grants exactly one caller permission to POST. Every retry
 * performs GET-only reconciliation against the persisted stable reference.
 */
export async function submitOrReconcilePaystackRefund(
  fetcher: typeof fetch,
  secret: string,
  claim: RefundSubmissionClaim,
): Promise<VerifiedRefund | null> {
  if (claim.submission_allowed === true) {
    try {
      const response = await fetcher("https://api.paystack.co/refund", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${secret}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          transaction: claim.payment_reference,
          amount: claim.amount_kobo,
          currency: claim.currency,
          reference: claim.refund_reference,
          customer_note: "TIMOVO trip refund",
          merchant_note: `Approved TIMOVO refund: ${claim.request_id}`,
        }),
      });
      const result = await response.json().catch(() => ({}));
      if (response.ok && result?.status && result?.data &&
        typeof result.data === "object") return result.data as VerifiedRefund;
      // A rejection can still be ambiguous (for example, duplicate reference).
      // Fall through to GET-only lookup; never issue another POST.
    } catch {
      // Network timeout is ambiguous. Fall through to GET-only lookup.
    }
  } else if (claim.reconciliation_only !== true) {
    return null;
  }

  return await findVerifiedPaystackRefund(fetcher, secret, claim);
}
