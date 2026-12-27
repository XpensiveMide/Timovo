import { isPaystackModeAllowed } from "./paystack-mode.ts";

const env = (values: Record<string, string | undefined>) => (name: string) => values[name];

Deno.test("test keys allow payment and payout test-mode operations", () => {
  if (!isPaystackModeAllowed("sk_test_example", "payments", env({}))) throw new Error("test payments should be allowed");
  if (!isPaystackModeAllowed("sk_test_example", "payouts", env({}))) throw new Error("test payouts should be allowed");
});

Deno.test("live payments require the payment approval flag", () => {
  if (isPaystackModeAllowed("sk_live_example", "payments", env({}))) throw new Error("live payments must default to locked");
  if (isPaystackModeAllowed("sk_live_example", "payments", env({ PAYSTACK_ALLOW_LIVE_PAYMENTS: "TRUE" }))) throw new Error("approval flag must be exact lowercase true");
  if (!isPaystackModeAllowed("sk_live_example", "payments", env({ PAYSTACK_ALLOW_LIVE_PAYMENTS: "true" }))) throw new Error("approved live payments should be allowed");
});

Deno.test("live payouts require their own separate approval flag", () => {
  if (isPaystackModeAllowed("sk_live_example", "payouts", env({ PAYSTACK_ALLOW_LIVE_PAYMENTS: "true" }))) throw new Error("payment approval must not unlock payouts");
  if (isPaystackModeAllowed("sk_live_example", "payouts", env({}))) throw new Error("live payouts must default to locked");
  if (!isPaystackModeAllowed("sk_live_example", "payouts", env({ PAYSTACK_ALLOW_LIVE_PAYOUTS: "true" }))) throw new Error("approved live payouts should be allowed");
});

Deno.test("live payout approval does not unlock live passenger payments", () => {
  if (isPaystackModeAllowed("sk_live_example", "payments", env({ PAYSTACK_ALLOW_LIVE_PAYOUTS: "true" }))) throw new Error("payout approval must not unlock payments");
});

Deno.test("missing or malformed Paystack keys are denied", () => {
  for (const key of [undefined, "", "pk_test_public", "sk_staging_example", "sk_live_"]) {
    if (isPaystackModeAllowed(key, "payouts", env({ PAYSTACK_ALLOW_LIVE_PAYOUTS: "true" }))) throw new Error("invalid key was allowed");
  }
});
