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

  if (modern && webhookSecret) {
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

export function isRefundReconciliationTransactionStatus(status: unknown): boolean {
  return ["success", "reversed"].includes(String(status ?? "").toLowerCase());
}

export async function fetchPaystackTransactionVerification(
  fetcher: typeof fetch,
  secretKey: string,
  reference: string,
): Promise<Response | null> {
  try {
    return await fetcher(
      `https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`,
      { headers: { Authorization: `Bearer ${secretKey}` } },
    );
  } catch {
    return null;
  }
}

export function getAllowedRefundSourceStatuses(targetStatus: string, transitions: Record<string, string[]>): string[] {
  return Object.entries(transitions).filter(([current, next]) => current === targetStatus || next.includes(targetStatus)).map(([current]) => current);
}
