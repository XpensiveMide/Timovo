export type VerifiedRefund = Record<string, unknown>;

/** Look up an existing Paystack refund by its stable reference and verify it
 * belongs to the expected payment with the exact amount and currency.
 * Returns null on absence, provider outage, or any mismatch.
 */
export async function findVerifiedPaystackRefund(
  fetcher: typeof fetch,
  secret: string,
  paymentReference: string,
  refundReference: string,
  expectedAmountKobo: number,
  expectedCurrency = "NGN",
): Promise<VerifiedRefund | null> {
  try {
    const lookupUrl = new URL("https://api.paystack.co/refund");
    lookupUrl.searchParams.set("reference", refundReference);
    const lookupResponse = await fetcher(lookupUrl, {
      headers: { Authorization: `Bearer ${secret}` },
    });
    const lookup = await lookupResponse.json().catch(() => ({}));
    if (!lookupResponse.ok || !lookup?.status || !Array.isArray(lookup?.data)) return null;
    const matches = lookup.data.filter((item: any) => String(item?.reference ?? "") === refundReference);
    if (matches.length !== 1) return null;
    const existing = matches[0];

    const txResponse = await fetcher(
      `https://api.paystack.co/transaction/verify/${encodeURIComponent(paymentReference)}`,
      { headers: { Authorization: `Bearer ${secret}` } },
    );
    const txResult = await txResponse.json().catch(() => ({}));
    const tx = txResult?.data;
    const refundTxId = typeof existing.transaction === "object"
      ? existing.transaction?.id
      : existing.transaction;
    if (!txResponse.ok || !txResult?.status || tx?.reference !== paymentReference ||
      !Number.isSafeInteger(Number(tx?.id)) || String(refundTxId) !== String(tx.id) ||
      existing.currency !== expectedCurrency || Number(existing.amount) !== expectedAmountKobo ||
      !["pending", "processing", "processed", "failed"].includes(String(existing.status ?? "").toLowerCase())) {
      return null;
    }
    return existing as VerifiedRefund;
  } catch {
    return null;
  }
}


export type RefundSubmissionClaim = {
  request_id: string;
  payment_reference: string;
  refund_reference: string;
  amount_kobo: number;
  submission_allowed: boolean;
  reconciliation_only?: boolean;
};

/** Submit at most once, then resolve the stable reference using GET requests.
 * A recovery claim is structurally incapable of entering the POST branch.
 */
export async function submitOrReconcilePaystackRefund(
  fetcher: typeof fetch,
  secret: string,
  claim: RefundSubmissionClaim,
): Promise<VerifiedRefund | null> {
  if (claim.submission_allowed === true) {
    try {
      await fetcher("https://api.paystack.co/refund", {
        method: "POST",
        headers: { Authorization: `Bearer ${secret}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          transaction: claim.payment_reference,
          amount: claim.amount_kobo,
          currency: "NGN",
          reference: claim.refund_reference,
          customer_note: "TIMOVO trip refund",
          merchant_note: `Approved TIMOVO refund: ${claim.request_id}`,
        }),
      });
    } catch {
      // A network exception is ambiguous. Never issue a second POST.
    }
  } else if (claim.reconciliation_only !== true) {
    return null;
  }

  return await findVerifiedPaystackRefund(
    fetcher,
    secret,
    claim.payment_reference,
    claim.refund_reference,
    claim.amount_kobo,
    "NGN",
  );
}
