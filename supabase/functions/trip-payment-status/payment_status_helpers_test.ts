import { definitivePaystackFailure } from "./payment_status_helpers.ts";

Deno.test("only final failed and abandoned Paystack states close a pending attempt", () => {
  if (definitivePaystackFailure("failed") !== "failed") throw new Error("failed was not recognised");
  if (definitivePaystackFailure("abandoned") !== "abandoned") throw new Error("abandoned was not recognised");
  for (const status of ["success", "pending", "ongoing", "processing", "queued", "reversed", null, undefined, 1]) {
    if (definitivePaystackFailure(status) !== null) throw new Error(`Non-final status was treated as a failure: ${String(status)}`);
  }
});
