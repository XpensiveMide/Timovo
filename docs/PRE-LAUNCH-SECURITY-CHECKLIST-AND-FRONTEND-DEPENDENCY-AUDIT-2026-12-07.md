# TIMOVO pre-launch security checklist and frontend dependency audit

**Date:** 2026-12-07  
**Branch reviewed:** `feature/timovo-live-trip-map`  
**Method:** Read-only GitHub source-tree and frontend inspection. No deployment, production mutation, user-record access, package installation, or external vulnerability scan was performed.

## Executive result

**Release decision remains NO-GO for public ride operations and live payments.** The codebase contains a substantial application and database foundation, but the current repository is unusually small for a production web application: the root contains `index.html`, `manifests.webmanifest`, `sw.js`, `README.txt`, a brand-board image, and a draft SQL file. There is no package manifest or lockfile, no checked-in automated test suite, no checked-in CI workflow, and no checked-in security-header configuration in the inspected branch tree.

This does not prove that no external Cloudflare/Supabase settings exist. Those settings must be inspected separately.

## Dependency and frontend findings

### 1. Supabase JavaScript CDN dependency is not pinned
The application loads:

```html
<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2"></script>
```

The major version is specified, but not an exact package version. No Subresource Integrity hash or `crossorigin` attribute was present on this script tag. No package manifest or lockfile is present to make the browser dependency reproducible.

**Risk:** the exact client code can change without a TIMOVO commit; a compromised or unexpected upstream release could affect every page load. A CDN outage can also prevent core app initialization.

**Required action:** choose and test a known compatible exact Supabase JS version; pin it; add integrity protection if the delivery method supports it; document the update process; run regression tests before version changes. Consider self-hosting/bundling only if a free, maintainable workflow is available. Do not blindly upgrade.

### 2. Service-worker cache paths do not match the checked-in manifest filename
The service worker precaches `./manifest.webmanifest`, but the checked-in file is `manifests.webmanifest` (plural). The HTML manifest link also points to `manifests.webmanifest`.

**Risk:** service-worker installation's `cache.addAll()` can fail because a requested precache path does not exist. This can break installation/offline shell caching. The earlier mobile audit also found no service-worker registration in `index.html`, so the worker is not currently activated by the inspected page.

**Required action:** decide whether offline/PWA support is actually in scope for the first release. If yes, make the manifest path consistent, register the worker deliberately, version the cache, handle install failures, and test update/rollback behaviour. Never cache authenticated API responses, private documents, live location, booking/payment mutations, or sensitive personal data. If offline support is deferred, remove misleading claims and keep the worker inactive until properly tested.

### 3. No dependency inventory or automated vulnerability gate
No `package.json`, npm/yarn/pnpm/bun lockfile, or dependency audit workflow exists in the inspected tree. The current browser dependency inventory is therefore not reproducible from a lockfile.

**Required action:** maintain an inventory of all external scripts, map tiles/geocoding services, fonts and other third-party resources; pin versions; record licenses and data-sharing implications; establish a repeatable audit and update cadence. Avoid introducing paid services without approval.

### 4. Security response headers are not version-controlled in this branch
No `_headers`, `_redirects`, `wrangler.toml`, `wrangler.json`, or equivalent checked-in hosting configuration was found in the root tree.

**Risk:** browser protections such as Content Security Policy, HSTS, frame restrictions, MIME sniffing protection, referrer policy and permissions policy cannot be confirmed from repository source alone.

**Required action:** inspect Cloudflare Pages dashboard/runtime response headers separately. Define a restrictive CSP compatible with required Supabase, map and CDN endpoints; set appropriate HSTS, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `Permissions-Policy`, and frame protection. Test the actual production response headers before changing them. Do not copy a CSP blindly: first inventory every required origin and test login, maps, realtime, uploads and any payment redirects.

### 5. Repository README is materially stale
The checked-in `README.txt` describes the repository as a visual/front-end prototype that does not create real bookings, store customer details, provide live GPS, process payments, or verify drivers. The current inspected code and connected Supabase schema contain booking, driver, location, messaging, verification and payment-attempt functionality.

**Risk:** operators and future contributors may misunderstand what is live, what is a prototype, and which workflows are safe to use.

**Required action:** replace the README with an accurate system overview, deployment ownership, environment boundaries, current limitations, incident contacts, backup instructions, and explicit no-go features. Never document secrets or private service-role keys.

## Consolidated pre-launch security checklist

Status meanings: **Verified** = observed in source/config during an audit; **Open** = not implemented, not verified, or requires testing; **Blocked** = release must not proceed until resolved.

### A. Identity and account security
- [ ] **Open:** verify production email confirmation, password policy, recovery, rate limits, session lifetime and refresh settings in Supabase Auth.
- [ ] **Open:** decide whether phone verification is required for passenger/driver operations; do not claim a phone is verified without proof.
- [ ] **Open:** evaluate MFA for administrators and privileged operators.
- [ ] **Open:** test account takeover recovery, duplicate registrations, abusive signups, and session revocation.
- [ ] **Open:** implement versioned driver and passenger policy acceptance with server-side enforcement.
- [ ] **Open:** implement fair suspension, appeal and reinstatement states enforced by trusted server-side logic.

### B. Database and API authorization
- [ ] **Blocked:** reduce authenticated/anon grants and default privileges to least privilege; explicitly remove unnecessary destructive privileges such as TRUNCATE from client roles.
- [ ] **Open:** test cross-account RLS for every sensitive table using separate passenger, driver, admin and anonymous accounts.
- [ ] **Open:** audit every SECURITY DEFINER function's authorization, execute grants, input bounds, fully qualified objects and transaction behaviour.
- [ ] **Open:** implement immutable admin/security audit events.
- [ ] **Open:** recover authoritative migration SQL/history before any schema remediation; do not invent replacement migrations from current schema guesses.
- [ ] **Open:** test role escalation, direct REST/RPC calls, forged IDs, stale sessions and concurrent requests.

### C. Driver onboarding and vehicle identity
- [ ] **Blocked:** add server-enforced vehicle approval, including reviewer, timestamp and rejection reason.
- [ ] **Blocked:** bind the accepted booking to the exact approved vehicle; never show a passenger a driver's latest vehicle as a substitute for the vehicle assigned to that trip.
- [ ] **Open:** require driver work-commitment and fitness-for-duty acceptance before becoming available.
- [ ] **Open:** test vehicle substitution, plate changes, expired documents, revoked approval and driver unavailability.
- [ ] **Open:** ensure passenger sees the approved vehicle type, make/model, colour and plate before pickup.

### D. Trip lifecycle, safety and communication
- [ ] **Blocked:** test booking/offer races, expiry, cancellation, reconnect and idempotency.
- [ ] **Blocked:** establish a staffed emergency/safety response process before accepting real passengers.
- [ ] **Open:** implement safe trip exit, incident escalation, evidence preservation and no unsafe automatic reassignment during an unresolved incident.
- [ ] **Open:** define trip message and location retention, closure and access expiry.
- [ ] **Open:** do not promise background location tracking on iOS/Android web browsers; test foreground permission loss, app suspension and reconnect.
- [ ] **Open:** voice notes, voice calls and video calls are not yet implemented in the inspected app; do not advertise them as available.
- [ ] **Open:** test poor network, device restart, duplicate realtime events and stale location display.

### E. Financial safety
- [ ] **Blocked:** implement an atomic, idempotent canonical payment-finalization flow and durable webhook event handling.
- [ ] **Blocked:** implement append-only financial ledger and provider-confirmed refund/reconciliation process before live payment collection.
- [ ] **Open:** define cancellation, no-show, driver earnings, platform commission and refund rules in clear customer-facing language.
- [ ] **Open:** reconcile payment provider records against bookings and ledger daily.
- [ ] **Open:** ensure timeout/retry and duplicate webhook events cannot double-charge or double-credit.

### F. Personal data and storage
- [ ] **Blocked:** configure strict driver-document upload size and type limits and validate file content server-side.
- [ ] **Open:** verify public profile-photo privacy expectations and prevent sensitive uploads to public storage.
- [ ] **Open:** implement document retention, legal hold, account deletion and orphaned-object cleanup.
- [ ] **Open:** prevent routine deletion of trip safety evidence and log privileged access.
- [ ] **Open:** run cross-user object path and signed-URL expiry tests.
- [ ] **Blocked:** complete encrypted database plus Storage backup and successful isolated restore.

### G. Frontend, hosting and supply chain
- [ ] **Blocked:** pin the Supabase JS client version and establish repeatable dependency review.
- [ ] **Open:** resolve the service-worker manifest filename mismatch or keep PWA support disabled until corrected.
- [ ] **Open:** confirm the worker is intentionally registered or not registered; do not leave contradictory offline claims.
- [ ] **Blocked:** verify production security response headers and a tested restrictive CSP.
- [ ] **Open:** update the stale README and document accurate feature availability.
- [ ] **Open:** verify no secrets, service-role keys, private credentials or test accounts are embedded in client code or repository history.
- [ ] **Open:** establish automated smoke tests and release checks.

### H. Real-device and operational readiness
- [ ] **Blocked:** test current iOS Safari on an iPhone and Android Chrome on a real device.
- [ ] **Open:** test location permission denied, revoked, approximate, unavailable and stale.
- [ ] **Open:** test driver/passenger flows with two independent accounts in each supported city.
- [ ] **Open:** test admin review, rejected documents, appeals, support escalation and incident handling.
- [ ] **Open:** establish incident response ownership, contact channel, support hours and escalation responsibility.
- [ ] **Open:** confirm legal, insurance, transport, tax and local operating requirements for each launch city.
- [ ] **Open:** run a limited controlled pilot with invited test participants before public marketing.

## Recommended execution order (free-first)

1. Preserve a full encrypted backup and prove restore before database or Storage changes.
2. Pin the Supabase JS dependency and fix or defer the service-worker mismatch.
3. Inspect actual Cloudflare production headers and configure/test a restrictive policy.
4. Build a small automated smoke/regression test suite for signup, login, booking, offer, acceptance, exact vehicle display, cancellation and location privacy.
5. Resolve database least-privilege and default-ACL risks in staging, then test all existing workflows.
6. Enforce vehicle approval and immutable trip-to-vehicle assignment.
7. Finish payment integrity and safety operations before real rides or money.
8. Conduct device tests and a controlled pilot.
9. Only then hold a formal go/no-go review.

## Explicit limits of this audit

- This was source/configuration inspection, not a penetration test, malware scan, dependency CVE scan, or live HTTP header capture.
- No database customer/driver rows, uploaded documents, GPS records, credentials or payment data were accessed.
- No files, database settings, RLS policies, privileges, Cloudflare settings or production resources were changed.
- The absence of hosting configuration in Git does not prove that equivalent settings are absent in the Cloudflare dashboard.
- The checklist is a release gate, not a claim that every item is already complete.

## Final release decision

**NO-GO for public launch, public driver onboarding at scale, and live payments.** Keep the feature branch isolated. The next engineering work should address the dependency pin, service-worker inconsistency, production headers, automated tests and then the previously identified P0 database/payment/vehicle/safety/recovery gaps.