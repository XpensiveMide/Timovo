import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { getPaystackKeyMode, livePaystackMutationsAllowed, paystackDomainMatches } from "./paystack-mode.ts";

Deno.test("accepts only explicitly recognisable Paystack secret-key modes", () => {
  assertEquals(getPaystackKeyMode("sk_test_abc123"), "test");
  assertEquals(getPaystackKeyMode("sk_live_abc123"), "live");
  assertEquals(getPaystackKeyMode("sk_unknown_abc123"), null);
  assertEquals(getPaystackKeyMode(""), null);
  assertEquals(getPaystackKeyMode(undefined), null);
});

Deno.test("test mode is allowed while live mutations require an explicit true flag", () => {
  assertEquals(livePaystackMutationsAllowed("test", undefined), true);
  assertEquals(livePaystackMutationsAllowed("live", undefined), false);
  assertEquals(livePaystackMutationsAllowed("live", "false"), false);
  assertEquals(livePaystackMutationsAllowed("live", "TRUE"), false);
  assertEquals(livePaystackMutationsAllowed("live", "true"), true);
});

Deno.test("provider domain must be present and exactly match the secret-key mode", () => {
  assertEquals(paystackDomainMatches("test", "test"), true);
  assertEquals(paystackDomainMatches("live", "live"), true);
  assertEquals(paystackDomainMatches(undefined, "live"), false);
  assertEquals(paystackDomainMatches(null, "test"), false);
  assertEquals(paystackDomainMatches("test", "live"), false);
});
