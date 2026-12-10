# TIMOVO Payment Edge Function Static Review — 2026-12-09

**Scope:** Read-only inspection of the two currently deployed Supabase Edge Functions.  
**Project:** `xgtqeoeuxlvqwyqyolki`  
**Production changes:** None. No function deployed, no secret read or changed, no payment initiated.

## 1. Deployed versions observed

| Function | Version | JWT verification |
|---|---:|---|
| `trip-payment-checkout` | 3 | Enabled |
| `paystack-webhook` | 2 | Disabled at gateway; handler performs signature verification |

Both deployed source files were retrieved for static review. The code reads secret values through environment variables; this review did not retrieve or expose their values.

## 2. Positive controls found

### Checkout
- Requires POST and a signed-in bearer token.
- Verifies the token with Supabase Auth.
- Checks that the booking belongs to the authenticated user.
- Requires an accepted booking, assigned driver, agreed fare and NGN currency before creating checkout.
- Calculates the amount in kobo from the database fare rather than trusting a client-supplied amount.
- Generates a server-side payment reference.
- Creates a payment-attempt record before calling Paystack.
- Uses a Paystack idempotency header.
- Does not return a checkout URL when Paystack initialization fails.

### Webhook
- Requires POST.
- Validates the Paystack signature before parsing and acting on the event.
- Supports a timestamped signature path with a five-minute tolerance and a legacy signature path.
- Ignores events other than `charge.success`.
- Looks up the server-created payment reference.
- Verifies the transaction with Paystack's verification endpoint.
- Checks transaction status, reference, currency and exact amount against the stored attempt.
- Uses a conditional update from pending to succeeded, and returns success for an already-succeeded attempt.

## 3. Items to address before calling payments production-ready

These are review findings and test requirements, not evidence that money has been lost or that the functions are currently exploitable.

### A. Webhook concurrency result
The webhook reads a pending attempt, then updates it with a conditional `status = pending` filter. The source does not inspect the number of rows actually updated. Under concurrent duplicate deliveries, one request may update the row while another updates zero rows; the latter could still return HTTP 200. The state transition remains conditional, but observability and acknowledgement semantics should be tightened.

**Required fix/test:** use an atomic database RPC or return the updated row and distinguish “already processed” from “won the state transition”; test two simultaneous copies of the same valid event.

### B. Checkout idempotency semantics
The request requires an idempotency key and sends it to Paystack, but the function's existing-pending lookup is by booking, payer and provider rather than by idempotency key. This can resume an existing pending checkout even if a caller sends a different key. Confirm that this is the intended user experience and ensure the database has the appropriate uniqueness and retry semantics.

**Required test:** same booking/same key repeated, same booking/different key, parallel requests, provider timeout after initialization, and retry after an unknown network outcome.

### C. Checkout persistence after provider success
After Paystack returns an authorization URL, the function updates the payment attempt with that URL but does not check the update error before returning the URL. If persistence fails, the user may reach checkout while TIMOVO has no saved checkout URL to resume.

**Required fix/test:** check the update result; define a recovery path that can verify the Paystack reference without creating a duplicate charge or attempt.

### D. Payment lifecycle completeness
The webhook handles `charge.success` only. The full product still needs a documented lifecycle for failed, abandoned, expired, reversed and refunded payments, reconciliation, support review, and the exact point at which a booking is considered paid.

**Required test:** no booking marked paid on a browser redirect alone; payment confirmation must come from a verified server-side transaction result.

### E. CORS preflight consistency
The checkout function's OPTIONS branch reflects the request origin in `Access-Control-Allow-Origin`, while the normal response applies an allowlist. Align preflight and normal response handling so only approved origins receive permissive CORS headers. CORS is not a substitute for authentication or authorization.

### F. Amount and provider response edge cases
Test malformed provider JSON, non-2xx provider responses, timeouts, repeated webhooks, unknown references, amount/currency mismatch, stale signatures, malformed signatures, and missing environment configuration. Confirm every failure leaves the attempt in a recoverable and auditable state.

## 4. Safe test plan (must run outside production)

1. Create a separate test Supabase project or isolated environment only after cost and access are explicitly approved.
2. Use Paystack test credentials only.
3. Create synthetic test accounts and synthetic bookings; never copy production personal data into test.
4. Run the concurrency, idempotency, timeout, amount mismatch, replay, refund and reconciliation cases above.
5. Verify database state after every test and confirm no duplicate successful payment state.
6. Confirm logs never contain bearer tokens, service-role keys, Paystack secret values, full card data or unnecessary personal information.
7. Only after all tests pass, prepare a reviewed change and explicit deployment plan.

## 5. Decision

Do not deploy a payment-function change based only on static review. Preserve the current deployed versions while the full backup and restore gate remains unmet. No live changes were made as part of this review.
