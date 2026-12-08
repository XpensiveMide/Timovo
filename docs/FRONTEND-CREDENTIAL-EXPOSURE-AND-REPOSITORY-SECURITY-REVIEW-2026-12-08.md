# TIMOVO frontend credential exposure and repository security review — 2026-12-08

## Scope

Read-only review of the current feature branch frontend (index.html), the live Supabase Edge Function inventory and source for trip-payment-checkout and paystack-webhook, plus targeted GitHub code searches for obvious service-role and payment-secret identifiers.

No production changes, secret reads, rotations, deployments, or payment actions were performed.

**Important coverage limitation:** the GitHub code-search connector indexes the repository default branch, not this feature branch. The feature-branch index.html was fetched directly and inspected. This review is not a complete scan of every historical Git object, deleted file, commit, build artifact, or secret-scanning alert. Therefore it cannot certify that no credential was ever committed and later removed. A full Git history scan and GitHub secret-scanning review remain required.

## Executive result

- No service-role key, Paystack secret key, or webhook secret was found in the inspected feature-branch index.html.
- The frontend contains the Supabase project URL and an `sb_publishable_` key. This is a public client key by design, not a server secret. It is safe to expose only when RLS and grants are correctly configured; the previous database ACL audit found important broad grants that remain unresolved.
- Both live payment Edge Functions are ACTIVE. Checkout requires a valid JWT and verifies the user with Supabase Auth before reading the booking through a service-role client. The service-role and Paystack credentials are read from Edge Function environment variables, not embedded in the frontend.
- The webhook verifies signatures and independently verifies the transaction with Paystack before updating the payment-attempt row. However, it does not atomically update the booking's payment state or create a durable payment ledger/inbox. This matches the previously documented payment NO-GO.
- No untrusted interpolation into HTML template strings was found in the inspected frontend. Dynamic notification, chat, profile, trip and report content is generally inserted using textContent or DOM nodes rather than HTML parsing.
- The frontend loads Supabase JS from an unpinned major-version CDN URL (`@supabase/supabase-js@2`) without Subresource Integrity. Pin a tested exact version and use a controlled dependency/update process before public launch.

## Findings

### P1 — checkout idempotency is not stable across browser retries

Frontend `startTripPayment()` generates a new `crypto.randomUUID()` each time the user invokes checkout and sends it as `idempotency_key`. A retry or second tap therefore uses a different key.

The Edge Function queries the latest pending attempt by booking and payer, then inserts a new attempt if it does not find a resumable checkout URL. It does not first look up an attempt by the supplied idempotency key, and the earlier database audit found no unique active-attempt constraint that safely arbitrates concurrent requests.

**Risk:** rapid repeated requests or concurrent invocations can create multiple pending payment attempts and potentially multiple provider initializations. Provider-side idempotency cannot safely repair a design that changes the key for every retry.

**Required repair:** generate and persist one client operation key per booking payment intent; enforce a database unique constraint on the appropriate payer/booking/idempotency tuple; reserve/finalize the attempt through an atomic RPC; return the same attempt for retries; test concurrent invocations.

### P1 — webhook does not finalize booking payment state

The live webhook:
1. validates the provider signature;
2. looks up the payment attempt by provider reference;
3. verifies the transaction with Paystack;
4. compares reference, status, currency and amount;
5. updates `trip_payment_attempts.status='succeeded'`.

It does not atomically transition the corresponding booking into a paid state, write a financial ledger entry, or record a durable webhook event/inbox. The attempt update is conditional on pending status, but a zero-row update is not explicitly distinguished from a successful update before returning HTTP 200.

**Risk:** the user interface and booking state can disagree with the payment provider; retries and concurrent webhook deliveries are not reconciled through a durable event record and atomic finalization. Payment success racing cancellation also remains unresolved.

**Required repair:** implement a single database finalization RPC that locks the payment attempt and booking, verifies the current allowed state, records a unique provider event/reference, updates the attempt and booking payment state, and appends an immutable ledger entry. Return success only after confirming the intended state was committed. Add reconciliation for delayed or duplicated events and a documented refund path.

### P2 — browser dependency is not pinned

The page imports Supabase JS from `https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2`. This floats within the v2 release line and has no SRI hash.

**Risk:** an upstream package/CDN change can alter the code served to every user without a corresponding reviewed TIMOVO commit.

**Required repair:** pin an exact tested package version, add SRI where the CDN supports stable integrity metadata, or bundle the dependency through a controlled build. Establish a routine update and vulnerability review.

### P2 — broad preflight origin reflection in checkout function

The checkout Edge Function's OPTIONS handler reflects the request's Origin into `Access-Control-Allow-Origin` for preflight requests. The ordinary response helper only reflects known TIMOVO Pages origins. CORS is not authentication and the endpoint still requires a valid user JWT and booking ownership, so this alone is not an authorization bypass.

**Required repair:** use the same explicit origin allow-list for preflight and ordinary responses; return no permissive CORS response for unknown origins. Keep JWT and booking ownership checks regardless of CORS.

### P2 — client-side profile save still conflicts with database grants

The browser directly updates `profiles` with full_name, phone and avatar_url. The previous live database privilege audit found authenticated users have SELECT but not UPDATE privilege on profiles. This UI operation is expected to fail under the current grants.

**Required repair:** use a narrow authenticated RPC deriving the target profile from auth.uid(), validate field lengths and allowed fields, and grant only EXECUTE to authenticated. Do not restore broad table UPDATE as a shortcut.

### P2 — admin document review remains a direct table mutation

The admin dashboard reads driver verification documents and performs review updates through the browser-facing table API. Earlier live audits found broad authenticated table privileges on sensitive tables and no immutable review history. The admin dashboard being hidden or visible in the browser is not a security boundary.

**Required repair:** move approve/reject actions to an admin-only SECURITY DEFINER RPC that checks admin_users, validates allowed transitions and records reviewer, timestamp, reason, and append-only history. Remove direct client UPDATE access.

### Positive frontend safety observations

- No service_role string or key-like credential assignment was found in the inspected index.html.
- No Paystack secret or webhook secret was found in the inspected index.html.
- The Supabase client key is explicitly an `sb_publishable_` key.
- Admin actions in the inspected UI call named admin RPCs for driver approval, service-city activation and safety-report review; these server-side RPCs were separately reviewed for admin membership checks.
- Notifications, chat bubbles, trip routes, counterpart names, and report descriptions are generally rendered through textContent and DOM nodes.
- The only inspected HTML template interpolation in an innerHTML assignment uses boolean-derived UI text/attributes, not user-supplied database content.
- The frontend does not use localStorage or sessionStorage directly in the inspected file; Supabase Auth manages its session through the SDK defaults.

## Live Edge Function inventory

- `trip-payment-checkout`: ACTIVE, version 3, JWT verification enabled.
- `paystack-webhook`: ACTIVE, version 2, JWT verification disabled as appropriate for a provider webhook; the function implements its own signature verification.

The Edge Function source contains environment-variable reads for PAYSTACK_SECRET_KEY, PAYSTACK_WEBHOOK_SECRET, SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY. Their values were not requested or exposed in this review. Do not move these values into frontend code, GitHub files, or client-visible logs.

The webhook supports a timestamped Paystack-Signature path when PAYSTACK_WEBHOOK_SECRET is configured and a legacy x-paystack-signature path using PAYSTACK_SECRET_KEY. Confirm the provider's currently configured signing mode and remove legacy fallback only after a controlled compatibility check. Keep webhook secrets in server-side environment configuration.

## Repository history and secret-scanning limitations

Targeted code searches for `service_role`, `SUPABASE_SERVICE_ROLE_KEY`, `PAYSTACK_SECRET_KEY`, and common Paystack secret patterns returned no indexed matches. These searches are not a complete history scan and the search connector indexes the default branch, not the feature branch.

Before launch:
1. Run a full-history secret scanner (for example, Gitleaks) against every branch and tag from a trusted computer.
2. Review GitHub secret-scanning alerts and push-protection status for the repository.
3. If any real secret was ever committed, revoke/rotate it at the provider even if the commit was later deleted; then inspect logs and access history.
4. Confirm Cloudflare Pages build output and Supabase Edge Function source do not publish server secrets.
5. Keep a record of the scan date, tool version, branches/tags scanned, findings, and remediation.

## Release decision

**NO-GO for public rides and live payments remains unchanged.** This review does not clear prior blockers: database TRUNCATE/default ACL exposure, booking idempotency and expiry, one-active-trip enforcement, exact approved vehicle binding, webhook/ledger/cancellation reconciliation, safety/support readiness, and verified backup/restore.

No production settings, secrets, database objects, data, or deployments were changed.
