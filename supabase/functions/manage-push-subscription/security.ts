export type ValidPushSubscription = {
  endpoint: string;
  keys: { p256dh: string; auth: string };
};

function safePushEndpoint(value: unknown): value is string {
  if (typeof value !== "string" || value.length === 0 || value.length > 2048) return false;
  try {
    const endpoint = new URL(value);
    const hostname = endpoint.hostname.toLowerCase().replace(/\\.$/, "");
    if (
      endpoint.protocol !== "https:" ||
      !hostname ||
      endpoint.username !== "" ||
      endpoint.password !== "" ||
      (endpoint.port !== "" && endpoint.port !== "443") ||
      hostname === "localhost" ||
      hostname.endsWith(".localhost") ||
      hostname.endsWith(".local") ||
      hostname.endsWith(".internal") ||
      hostname.endsWith(".test") ||
      hostname.endsWith(".lan") ||
      hostname.endsWith(".corp") ||
      hostname.endsWith(".intranet") ||
      hostname === "home.arpa" ||
      hostname.endsWith(".home.arpa") ||
      hostname.includes(":") ||
      /^\d{1,3}(\.\d{1,3}){3}$/.test(hostname)
    ) return false;
    return true;
  } catch {
    return false;
  }
}

function isBase64UrlOfLength(value: unknown, expectedBytes: number): value is string {
  if (typeof value !== "string" || !/^[A-Za-z0-9_-]+$/.test(value)) return false;
  // Base64url length for these fixed Web Push key sizes is deterministic.
  const expectedChars = Math.ceil((expectedBytes * 8) / 6);
  if (value.length !== expectedChars) return false;
  try {
    const base64 = value.replace(/-/g, "+").replace(/_/g, "/");
    const decoded = atob(base64 + "=".repeat((4 - base64.length % 4) % 4));
    return decoded.length === expectedBytes && (expectedBytes !== 65 || decoded.charCodeAt(0) === 4);
  } catch {
    return false;
  }
}

export function validSubscription(value: unknown): value is ValidPushSubscription {
  if (!value || typeof value !== "object" || Array.isArray(value)) return false;
  const item = value as Record<string, unknown>;
  if (!safePushEndpoint(item.endpoint)) return false;
  if (!item.keys || typeof item.keys !== "object" || Array.isArray(item.keys)) return false;
  const keys = item.keys as Record<string, unknown>;
  // RFC 8291 subscription keys: uncompressed P-256 public key (65 bytes)
  // and authentication secret (16 bytes), both base64url encoded.
  return isBase64UrlOfLength(keys.p256dh, 65) &&
    isBase64UrlOfLength(keys.auth, 16);
}

export function validUnsubscribeEndpoint(value: unknown): value is string {
  return safePushEndpoint(value);
}

/** A subscription may only be created or refreshed by its current owner. */
export function subscriptionOwnedByUser(
  existingUserId: string | null | undefined,
  authenticatedUserId: string,
): boolean {
  return existingUserId == null || existingUserId === authenticatedUserId;
}
