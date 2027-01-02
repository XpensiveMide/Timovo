export function hex(bytes: Uint8Array): string {
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

export async function hmacSha512(secret: string, message: Uint8Array): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-512" }, false, ["sign"],
  );
  const payload = new Uint8Array(message.byteLength);
  payload.set(message);
  return hex(new Uint8Array(await crypto.subtle.sign("HMAC", key, payload.buffer)));
}

export function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

export async function verifyPaystackSignature(
  raw: Uint8Array,
  headers: Headers,
  webhookSecret: string | undefined,
  secretKey: string,
  nowSeconds = Date.now() / 1000,
): Promise<boolean> {
  const modern = headers.get("Paystack-Signature");
  const legacy = headers.get("x-paystack-signature");

  if (modern) {
    // Never downgrade to the legacy signature when a modern signature header
    // is present. A missing modern secret is a configuration failure, not a
    // reason to accept a different signature scheme on the same request.
    if (!webhookSecret) return false;
    const parts = modern.split(",");
    const timestamp = parts.find((p) => p.startsWith("t="))?.slice(2);
    const signatures = parts.filter((p) => p.startsWith("v1=")).map((p) => p.slice(3).split(":").pop() ?? "");
    const ts = Number(timestamp);
    if (!timestamp || !Number.isFinite(ts) || Math.abs(nowSeconds - ts) > 300) return false;

    const prefix = new TextEncoder().encode(`${timestamp}.`);
    const signed = new Uint8Array(prefix.length + raw.length);
    signed.set(prefix);
    signed.set(raw, prefix.length);
    const expected = await hmacSha512(webhookSecret, signed);
    return signatures.some((sig) =>
      /^[a-f0-9]{128}$/i.test(sig) && constantTimeEqual(expected, sig.toLowerCase())
    );
  }

  if (legacy) {
    const expected = await hmacSha512(secretKey, raw);
    return /^[a-f0-9]{128}$/i.test(legacy) && constantTimeEqual(expected, legacy.toLowerCase());
  }
  return false;
}

export type RefundRecord = {
  transaction?: unknown;
  amount?: unknown;
  currency?: unknown;
  status?: unknown;
  updated_at?: unknown;
  updatedAt?: unknown;
};

export function refundHistoryContainsEvent(
  refunds: RefundRecord[],
  transactionId: number,
  amount: number,
  currency: string,
  status: string,
): boolean {
  return refunds.some((refund) =>
    Number(refund.transaction) === transactionId &&
    Number(refund.amount) === amount &&
    refund.currency === currency &&
    refund.status === status
  );
}

export function aggregateProcessedRefunds(
  refunds: RefundRecord[],
  transactionId: number,
): { processedRefundKobo: number; latestProviderUpdate: number } {
  let processedRefundKobo = 0;
  let latestProviderUpdate = 0;
  for (const refund of refunds) {
    const refundAmount = Number(refund.amount);
    const updatedAt = Date.parse(String(refund.updated_at ?? refund.updatedAt ?? ""));
    if (
      Number(refund.transaction) !== transactionId ||
      refund.currency !== "NGN" ||
      !Number.isSafeInteger(refundAmount) || refundAmount <= 0 ||
      !["pending", "processing", "needs-attention", "failed", "processed"].includes(String(refund.status)) ||
      !Number.isFinite(updatedAt)
    ) {
      throw new Error("Paystack refund history contains an invalid record");
    }
    if (refund.status === "processed") processedRefundKobo += refundAmount;
    latestProviderUpdate = Math.max(latestProviderUpdate, updatedAt);
  }
  if (!Number.isSafeInteger(processedRefundKobo)) {
    throw new Error("Paystack processed refund total is invalid");
  }
  return { processedRefundKobo, latestProviderUpdate };
}


export type VerifiedPaystackTransaction = {
  id: number;
  reference: string;
  amount: number;
  currency: string;
  status?: string;
};

export async function verifyPaystackTransaction(
  fetcher: typeof fetch,
  secretKey: string,
  reference: string,
  expectedAmountKobo: number,
  expectedCurrency: string,
  requireSuccess: boolean,
): Promise<VerifiedPaystackTransaction | null> {
  let response: Response;
  try {
    response = await fetcher(
      `https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`,
      { headers: { Authorization: `Bearer ${secretKey}` } },
    );
  } catch {
    return null;
  }
  const body = await response.json().catch(() => null);
  const tx = body?.data;
  if (
    !response.ok || body?.status !== true ||
    tx?.reference !== reference ||
    tx?.currency !== expectedCurrency ||
    Number(tx?.amount) !== expectedAmountKobo ||
    !Number.isSafeInteger(Number(tx?.id)) ||
    (requireSuccess && tx?.status !== "success")
  ) return null;
  return {
    id: Number(tx.id),
    reference: tx.reference,
    amount: Number(tx.amount),
    currency: tx.currency,
    status: typeof tx.status === "string" ? tx.status : undefined,
  };
}

export async function fetchAllPaystackRefunds(
  fetcher: typeof fetch,
  secretKey: string,
  transactionId: number,
  maxPages = 20,
): Promise<RefundRecord[] | null> {
  const refunds: RefundRecord[] = [];
  for (let page = 1; page <= maxPages; page++) {
    let response: Response;
    try {
      response = await fetcher(
        `https://api.paystack.co/refund?transaction=${encodeURIComponent(String(transactionId))}&perPage=100&page=${page}`,
        { headers: { Authorization: `Bearer ${secretKey}` } },
      );
    } catch {
      return null;
    }
    const body = await response.json().catch(() => null);
    if (!response.ok || body?.status !== true || !Array.isArray(body?.data)) return null;
    refunds.push(...body.data);
    if (body.data.length < 100) return refunds;
  }
  return null;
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
  const tx = await verifyPaystackTransaction(
    fetcher, secretKey, paymentReference, expectedAmountKobo, expectedCurrency, false,
  );
  if (!tx || !["success", "reversed"].includes(String(tx.status ?? "").toLowerCase())) {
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

export function parseRefundWebhookAmount(
  amount: unknown,
  currency: unknown,
  expectedCurrency: string,
  maximumAmountKobo: number,
): number | null {
  if (currency !== expectedCurrency || !Number.isSafeInteger(maximumAmountKobo) || maximumAmountKobo <= 0) return null;
  if (typeof amount !== "string" && typeof amount !== "number") return null;
  const raw = String(amount);
  if (!/^\d+$/.test(raw)) return null;
  const parsed = Number(raw);
  if (!Number.isSafeInteger(parsed) || parsed <= 0 || parsed > maximumAmountKobo) return null;
  return parsed;
}


const REFUND_WEBHOOK_TRANSITIONS: Record<string, string[]> = {
  requested: ["pending", "processing", "needs_attention", "failed", "processed"],
  approved: ["pending", "processing", "needs_attention", "failed", "processed"],
  processing: ["needs_attention", "failed", "processed"],
  pending: ["processing", "needs_attention", "failed", "processed"],
  needs_attention: ["processing", "failed", "processed"],
  failed: ["processed"],
  processed: [],
};

/** Processed is terminal; duplicate events for the same state remain idempotently acceptable. */
export function canApplyRefundWebhookTransition(currentStatus: string, nextStatus: string): boolean {
  return currentStatus === nextStatus ||
    (REFUND_WEBHOOK_TRANSITIONS[currentStatus] ?? []).includes(nextStatus);
}

/** True when a compare-and-set loser is now a duplicate or stale event. */
export function isConcurrentRefundEventStale(currentStatus: string, nextStatus: string): boolean {
  return currentStatus === nextStatus || !canApplyRefundWebhookTransition(currentStatus, nextStatus);
}

export function matchUniqueRefundRequest(
  rows: Array<{id:string;status:string;amount:number;provider_refund_id:string|null}>,
  amountKobo: number,
  providerRefundId?: string | null,
  allowMissingProviderId = false,
  allowedStatuses = ["requested", "approved", "processing", "pending", "needs_attention", "failed", "processed"],
) {
  if (!Number.isSafeInteger(amountKobo) || amountKobo <= 0) return null;
  const matches = rows.filter((row) =>
    allowedStatuses.includes(row.status) &&
    Math.round(Number(row.amount) * 100) === amountKobo &&
    (providerRefundId == null
      ? true
      : String(row.provider_refund_id ?? "") === String(providerRefundId) ||
        (allowMissingProviderId && row.provider_refund_id == null))
  );
  return matches.length === 1 ? matches[0] : null;
}


export type PaystackWebhookIdentity = {
  idempotencyKey: string;
  resourceReference: string;
};

export function buildPaystackWebhookIdentity(
  environment: "test" | "live",
  eventName: string,
  data: Record<string, unknown>,
  payloadSha256: string,
): PaystackWebhookIdentity | null {
  const supported = new Set([
    "charge.success",
    "transfer.success", "transfer.failed", "transfer.reversed",
    "refund.pending", "refund.processing", "refund.needs-attention",
    "refund.failed", "refund.processed",
  ]);
  if (!supported.has(eventName) || !/^[a-f0-9]{64}$/.test(payloadSha256)) return null;

  let resourceReference = "";
  if (eventName === "charge.success" || eventName.startsWith("transfer.")) {
    resourceReference = String(data.reference ?? "").trim();
  } else {
    const refundIdentity = data.id ?? data.refund_reference ?? data.reference;
    if (refundIdentity != null && String(refundIdentity).trim()) {
      resourceReference = "refund:" + String(refundIdentity).trim();
    } else {
      const transaction = data.transaction_reference ??
        (typeof data.transaction === "object" && data.transaction !== null
          ? (data.transaction as Record<string, unknown>).reference
          : undefined) ?? "unknown";
      resourceReference = "refund-fallback:" + String(transaction) + ":" +
        String(data.amount ?? "unknown") + ":" + payloadSha256;
    }
  }

  if (!resourceReference || resourceReference.length > 512) return null;
  const idempotencyKey = `paystack:${environment}:${eventName}:${resourceReference}`;
  if (idempotencyKey.length > 512) return null;
  return { idempotencyKey, resourceReference };
}
