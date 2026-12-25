export type RefundClaim = {
 action:"submit"|"reconcile"; request_id:string; payment_reference:string;
 amount_kobo:number; currency:string; refund_reference:string; request_status:"approved"|"processing"|"needs_attention"|"processed";
};
export function validateRefundMatch(refund:any,transactionId:number,claim:RefundClaim) {
 const tx=typeof refund?.transaction==="object"?refund.transaction?.id:refund?.transaction;
 return String(refund?.reference??"")===claim.refund_reference
  && String(tx)===String(transactionId) && refund?.currency===claim.currency
  && Number(refund?.amount)===claim.amount_kobo && Number.isSafeInteger(Number(refund?.id))
  && ["pending","processing","processed","failed","needs_attention","needs-attention"].includes(String(refund?.status??"").toLowerCase());
}
export async function findExistingRefund(fetcher:typeof fetch,secret:string,claim:RefundClaim) {
 const u=new URL("https://api.paystack.co/refund");u.searchParams.set("reference",claim.refund_reference);
 const response=await fetcher(u,{headers:{Authorization:`Bearer ${secret}`}}).catch(()=>null);
 if(!response?.ok)return null;
 const result=await response.json().catch(()=>({}));
 const rows=Array.isArray(result?.data)?result.data:result?.data&&typeof result.data==="object"?[result.data]:[];
 const matches=rows.filter((r:any)=>String(r?.reference??"")===claim.refund_reference);
 if(!result?.status||matches.length!==1)return null;
 const txResponse=await fetcher(`https://api.paystack.co/transaction/verify/${encodeURIComponent(claim.payment_reference)}`,
  {headers:{Authorization:`Bearer ${secret}`}}).catch(()=>null);
 if(!txResponse?.ok)return null;
 const txResult=await txResponse.json().catch(()=>({})),tx=txResult?.data;
 if(!txResult?.status||tx?.reference!==claim.payment_reference||tx?.currency!==claim.currency
  ||!Number.isSafeInteger(Number(tx?.id))||!Number.isSafeInteger(Number(tx?.amount))
  ||Number(tx.amount)<claim.amount_kobo||!["success","reversed"].includes(String(tx?.status??"").toLowerCase()))return null;
 return validateRefundMatch(matches[0],Number(tx.id),claim)?matches[0]:null;
}


async function verifyPaystackRefundTransaction(
  fetcher: typeof fetch, secretKey: string, reference: string, expectedAmountKobo: number, expectedCurrency: string,
) {
  let response: Response;
  try {
    response = await fetcher(`https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`, {
      headers: { Authorization: `Bearer ${secretKey}` },
    });
  } catch { return null; }
  const body = await response.json().catch(() => null);
  const tx = body?.data;
  if (!response.ok || body?.status !== true || tx?.reference !== reference ||
    tx?.currency !== expectedCurrency || Number(tx?.amount) !== expectedAmountKobo ||
    !Number.isSafeInteger(Number(tx?.id)) ||
    !["success", "reversed"].includes(String(tx?.status ?? "").toLowerCase())) return null;
  return { id: Number(tx.id), status: String(tx.status) };
}

export type PaystackRefundObservation = {
  processedRefundKobo: number;
  observedAt: string;
};

export async function fetchAuthoritativeProcessedRefundTotal(
  fetcher: typeof fetch,
  secretKey: string,
  paymentReference: string,
  expectedCurrency: string,
  expectedAmountKobo: number,
  observedAt = new Date().toISOString(),
): Promise<PaystackRefundObservation> {
  const tx = await verifyPaystackRefundTransaction(fetcher, secretKey, paymentReference, expectedAmountKobo, expectedCurrency);
  if (!tx) {
    throw new Error("Paystack transaction verification failed");
  }

  const scan = async () => {
    const records: Array<Record<string, unknown>> = [];
    for (let page = 1; page <= 100; page++) {
      const url = new URL("https://api.paystack.co/refund");
      url.searchParams.set("transaction", String(tx.id));
      url.searchParams.set("perPage", "100");
      url.searchParams.set("page", String(page));
      let response: Response;
      try {
        response = await fetcher(url, { headers: { Authorization: `Bearer ${secretKey}` } });
      } catch {
        throw new Error("Paystack refund history unavailable");
      }
      const body = await response.json().catch(() => null);
      if (!response.ok || body?.status !== true || !Array.isArray(body?.data) || body.data.length > 100) {
        throw new Error("Paystack refund history unavailable");
      }
      records.push(...body.data);
      if (body.data.length < 100) break;
      if (page === 100) throw new Error("Paystack refund history exceeds safe pagination limit");
    }

    const normalized = records.map((refund) => {
      const transaction = typeof refund.transaction === "object" && refund.transaction !== null
        ? (refund.transaction as Record<string, unknown>).id
        : refund.transaction;
      const id = Number(refund.id);
      const amount = Number(refund.amount);
      const status = String(refund.status ?? "").toLowerCase().replaceAll("-", "_");
      const currency = String(refund.currency ?? "");
      const updatedAt = String(refund.updatedAt ?? refund.updated_at ?? "");
      if (
        !Number.isSafeInteger(id) || id <= 0 ||
        String(transaction) !== String(tx.id) ||
        currency !== expectedCurrency ||
        !Number.isSafeInteger(amount) || amount <= 0 ||
        !["pending", "processing", "needs_attention", "failed", "processed"].includes(status) ||
        (updatedAt && !Number.isFinite(Date.parse(updatedAt)))
      ) throw new Error("Paystack refund history contains an invalid record");
      return { id, transaction: String(transaction), amount, currency, status, updatedAt };
    }).sort((a, b) => a.id - b.id);

    if (new Set(normalized.map((refund) => refund.id)).size !== normalized.length) {
      throw new Error("Paystack refund history contains duplicate records");
    }
    const processedRefundKobo = normalized.reduce(
      (sum, refund) => sum + (refund.status === "processed" ? refund.amount : 0), 0,
    );
    if (!Number.isSafeInteger(processedRefundKobo) || processedRefundKobo > expectedAmountKobo) {
      throw new Error("Paystack processed refund total exceeds the original payment");
    }
    return {
      processedRefundKobo,
      fingerprint: JSON.stringify(normalized),
    };
  };

  // Paystack pagination has no documented cross-page snapshot token. Two identical
  // complete scans reduce the risk of accepting a list that changed while paging.
  const first = await scan();
  const second = await scan();
  if (first.fingerprint !== second.fingerprint || first.processedRefundKobo !== second.processedRefundKobo) {
    throw new Error("Paystack refund history changed during reconciliation");
  }
  return { processedRefundKobo: second.processedRefundKobo, observedAt };
}


export type RefundSubmissionOutcome = {
  refundData: Record<string, unknown> | null;
  mode: "submitted" | "reconciled" | "unconfirmed";
  failure: "timeout" | "provider_response" | null;
};

/**
 * Performs at most one provider submission. Any ambiguous result is resolved
 * by a lookup using the stable refund reference; this helper never retries POST.
 * A later invocation with action="reconcile" is lookup-only.
 */
export async function submitOrReconcileRefund(
  fetcher: typeof fetch,
  secretKey: string,
  claim: RefundClaim,
): Promise<RefundSubmissionOutcome> {
  if (claim.action === "reconcile") {
    return {
      refundData: await findExistingRefund(fetcher, secretKey, claim),
      mode: "reconciled",
      failure: null,
    };
  }

  let response: Response | null = null;
  let result: any = {};
  try {
    response = await fetcher("https://api.paystack.co/refund", {
      method: "POST",
      headers: { Authorization: `Bearer ${secretKey}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        transaction: claim.payment_reference,
        amount: Number(claim.amount_kobo),
        currency: claim.currency,
        reference: claim.refund_reference,
        customer_note: "TIMOVO trip refund",
        merchant_note: `Approved TIMOVO refund: ${claim.request_id}`,
      }),
    });
    result = await response.json().catch(() => ({}));
  } catch {
    response = null;
  }

  if (response?.ok && result?.status === true && result?.data && typeof result.data === "object") {
    return { refundData: result.data, mode: "submitted", failure: null };
  }

  const refundData = await findExistingRefund(fetcher, secretKey, claim);
  if (refundData) return { refundData, mode: "reconciled", failure: null };
  return {
    refundData: null,
    mode: "unconfirmed",
    failure: response ? "provider_response" : "timeout",
  };
}
