import { subscriptionOwnedByUser, validSubscription, validUnsubscribeEndpoint } from "./security.ts";

function encodedKey(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).split("+").join("-").split("/").join("_").replaceAll("=", "");
}

const validKeys = {
  p256dh: encodedKey(Uint8Array.from([4, ...new Array(64).fill(1)])),
  auth: encodedKey(Uint8Array.from(new Array(16).fill(2))),
};

Deno.test("new subscriptions may be claimed when no owner exists", () => {
  if (!subscriptionOwnedByUser(null, "user-a")) throw new Error("Expected unowned subscription to be claimable");
});

Deno.test("same account may refresh its own subscription", () => {
  if (!subscriptionOwnedByUser("user-a", "user-a")) throw new Error("Expected existing owner to refresh");
});

Deno.test("another account cannot take over a subscription", () => {
  if (subscriptionOwnedByUser("user-a", "user-b")) throw new Error("Cross-account takeover must be rejected");
});

Deno.test("valid HTTPS push subscription is accepted", () => {
  const value = {
    endpoint: "https://push.example.com/subscription/abc",
    keys: { p256dh: validKeys.p256dh, auth: validKeys.auth },
  };
  if (!validSubscription(value)) throw new Error("Expected valid subscription");
});

Deno.test("HTTP endpoints and malformed key material are rejected", () => {
  const insecure = {
    endpoint: "http://push.example.com/subscription/abc",
    keys: { p256dh: "A".repeat(87), auth: "B".repeat(22) },
  };
  const malformedKeys = {
    endpoint: "https://push.example.com/subscription/abc",
    keys: { p256dh: "short", auth: "short" },
  };
  if (validSubscription(insecure)) throw new Error("HTTP endpoint must be rejected");
  if (validSubscription(malformedKeys)) throw new Error("Malformed keys must be rejected");
});

Deno.test("subscription endpoint credentials are rejected", () => {
  const value = {
    endpoint: "https://user:password@push.example.com/subscription/abc",
    keys: { p256dh: "A".repeat(87), auth: "B".repeat(22) },
  };
  if (validSubscription(value)) throw new Error("Credential-bearing endpoint must be rejected");
});

Deno.test("wrong cryptographic key lengths are rejected", () => {
  const value = {
    endpoint: "https://push.example.com/subscription/abc",
    keys: { p256dh: "A".repeat(65), auth: validKeys.auth },
  };
  if (validSubscription(value)) throw new Error("Incorrect P-256 key length must be rejected");
});

Deno.test("unsubscribe accepts a normal HTTPS push endpoint", () => {
  if (!validUnsubscribeEndpoint("https://push.example.com/subscription/abc")) {
    throw new Error("Expected valid HTTPS endpoint");
  }
});

Deno.test("unsubscribe rejects insecure, credential-bearing, and oversized endpoints", () => {
  for (const endpoint of [
    "http://push.example.com/subscription/abc",
    "https://user:password@push.example.com/subscription/abc",
    "https://push.example.com/" + "a".repeat(2050),
    "",
    null,
    123,
  ]) {
    if (validUnsubscribeEndpoint(endpoint)) {
      throw new Error("Invalid unsubscribe endpoint was accepted");
    }
  }
});

Deno.test("private, local and non-standard endpoint destinations are rejected", () => {
  const blockedEndpoints = [
    "https://localhost/subscription/abc",
    "https://service.local/subscription/abc",
    "https://127.0.0.1/subscription/abc",
    "https://192.168.1.20/subscription/abc",
    "https://push.example.com:8443/subscription/abc",
    "https://localhost./subscription/abc",
    "https://internal.local./subscription/abc",
    "https://[::1]/subscription/abc",
    "https://2130706433/subscription/abc",
    "https://0x7f000001/subscription/abc",
    "https://0177.0.0.1/subscription/abc",
    "https://127.1/subscription/abc",
    "https://0.0.0.0/subscription/abc",
    "https://[fc00::1]/subscription/abc",
    "https://[fe80::1]/subscription/abc",
    "https://printer.lan/subscription/abc",
    "https://router.home.arpa/subscription/abc",
  ];
  for (const endpoint of blockedEndpoints) {
    const value = { endpoint, keys: validKeys };
    if (validSubscription(value)) {
      throw new Error(`Unsafe endpoint must be rejected: ${endpoint}`);
    }
  }
});

Deno.test("unsubscribe endpoint applies the same destination checks", () => {
  for (const endpoint of [
    "http://push.example.com/subscription/abc",
    "https://localhost/subscription/abc",
    "https://push.example.com:9443/subscription/abc",
  ]) {
    if (validUnsubscribeEndpoint(endpoint)) {
      throw new Error("Unsafe unsubscribe endpoint must be rejected");
    }
  }
});
