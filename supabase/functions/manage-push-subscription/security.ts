export type ValidPushSubscription = {
  endpoint: string;
  keys: { p256dh: string; auth: string };
};

export function validSubscription(value: unknown): value is ValidPushSubscription {
  if (!value || typeof value !== "object" || Array.isArray(value)) return false;
  const item = value as Record<string, unknown>;
  if (typeof item.endpoint !== "string" || item.endpoint.length > 2048) return false;
  try {
    const endpoint = new URL(item.endpoint);
    if (endpoint.protocol !== "https:" || !endpoint.hostname) return false;
  } catch {
    return false;
  }
  if (!item.keys || typeof item.keys !== "object" || Array.isArray(item.keys)) return false;
  const keys = item.keys as Record<string, unknown>;
  return typeof keys.p256dh === "string" &&
    /^[A-Za-z0-9_-]{40,160}$/.test(keys.p256dh) &&
    typeof keys.auth === "string" &&
    /^[A-Za-z0-9_-]{16,64}$/.test(keys.auth);
}

/** A subscription may only be created or refreshed by its current owner. */
export function subscriptionOwnedByUser(
  existingUserId: string | null | undefined,
  authenticatedUserId: string,
): boolean {
  return existingUserId == null || existingUserId === authenticatedUserId;
}
