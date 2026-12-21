export type DefinitivePaystackFailure = "failed" | "abandoned";

export function definitivePaystackFailure(status: unknown): DefinitivePaystackFailure | null {
  return status === "failed" || status === "abandoned" ? status : null;
}
