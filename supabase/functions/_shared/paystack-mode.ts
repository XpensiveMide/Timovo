export type PaystackKeyMode = "test" | "live";

export function getPaystackKeyMode(secret: string | undefined): PaystackKeyMode | null {
  if (typeof secret !== "string") return null;
  if (/^sk_test_[A-Za-z0-9]+$/.test(secret)) return "test";
  if (/^sk_live_[A-Za-z0-9]+$/.test(secret)) return "live";
  return null;
}

export function livePaystackMutationsAllowed(mode: PaystackKeyMode, flag: string | undefined): boolean {
  return mode === "test" || (mode === "live" && flag === "true");
}

export function paystackDomainMatches(domain: unknown, mode: PaystackKeyMode): boolean {
  return domain === mode;
}
