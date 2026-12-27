export type PaystackOperation = "payments" | "payouts";

export function isPaystackModeAllowed(
  secretKey: string | undefined,
  operation: PaystackOperation,
  getEnv: (name: string) => string | undefined,
): boolean {
  if (!secretKey || !/^sk_(test|live)_.+/.test(secretKey)) return false;
  if (secretKey.startsWith("sk_test_")) return true;
  const approvalFlag = operation === "payouts"
    ? "PAYSTACK_ALLOW_LIVE_PAYOUTS"
    : "PAYSTACK_ALLOW_LIVE_PAYMENTS";
  return getEnv(approvalFlag) === "true";
}
