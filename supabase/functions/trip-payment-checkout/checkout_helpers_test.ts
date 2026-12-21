import { normalizeCheckoutIdempotencyKey } from "./checkout_helpers.ts";

Deno.test("checkout idempotency key accepts non-empty strings up to 120 characters", () => {
  if (normalizeCheckoutIdempotencyKey("550e8400-e29b-41d4-a716-446655440000") !== "550e8400-e29b-41d4-a716-446655440000") throw new Error("UUID key rejected");
  if (normalizeCheckoutIdempotencyKey("  retry-key  ") !== "retry-key") throw new Error("Key was not normalized");
  if (normalizeCheckoutIdempotencyKey("x".repeat(120)) !== "x".repeat(120)) throw new Error("120-character key rejected");
});

Deno.test("checkout idempotency key rejects malformed values", () => {
  for (const value of [undefined, null, 123, {}, [], "", "   ", "x".repeat(121)]) {
    if (normalizeCheckoutIdempotencyKey(value) !== null) throw new Error(`Invalid key accepted: ${String(value)}`);
  }
});
