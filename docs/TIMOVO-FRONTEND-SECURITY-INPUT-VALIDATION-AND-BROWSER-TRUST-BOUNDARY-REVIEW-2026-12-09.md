# TIMOVO Frontend Security, Input Validation and Browser Trust-Boundary Review

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Scope:** Read-only review of the current `index.html` frontend, service-worker/header file availability, and live public-schema RLS policy definitions. No code, database, hosting, or production settings were changed.

## Executive summary

The inspected frontend generally renders user-controlled names, messages, reviews, route details, and safety-report text with `textContent` or DOM node creation. This is a positive XSS-prevention pattern. The dynamic `innerHTML` assignments inspected are mostly fixed application markup rather than interpolated user content. External links opened in a new tab use `rel="noopener noreferrer"`.

However, the app currently loads the Supabase JavaScript SDK from an unpinned major-version CDN URL, and the repository branch did not expose a Cloudflare `_headers` or `_redirects` file at the expected root paths. The HTML head also contains no Content Security Policy meta tag. Therefore, strong browser-side security headers and dependency integrity could not be confirmed. Several client-side validation rules are UX checks only and must be repeated at the database/API boundary.

The RLS review also found a high-impact trust-boundary issue: eligible local drivers can select pending booking rows, and the policy applies to the whole row rather than limiting columns to the minimum dispatch information. This means sensitive booking columns may be available to those drivers through direct API requests even if the current UI displays only a subset.

## Positive controls observed

1. **Safe text rendering:** many database-sourced values (names, chat bodies, review comments, safety-report descriptions, vehicle details, route names, admin notes) are assigned using `textContent` or created as text nodes.
2. **Static markup templates:** the inspected template-literal `innerHTML` blocks for driver/admin dashboards contain fixed markup and no direct interpolation of user/database values. Re-check this whenever templates are changed.
3. **External new-tab links:** the inspected map and signed-document links set `rel="noopener noreferrer"` alongside `target="_blank"`.
4. **Map URL construction:** live coordinates are converted to numbers and URL-encoded before constructing OpenStreetMap URLs. A stale/invalid coordinate still needs explicit validation before use.
5. **Publishable frontend key:** the HTML contains a Supabase publishable key, not an observed service-role key. A publishable key is expected in a browser app; it is safe only when database RLS, Storage policies, and server-side authorization are correct.
6. **File UX checks:** profile-photo and driver-document forms check expected MIME types and size limits before upload. These checks are helpful UX but are not a server-side security boundary.

## Findings and launch implications

### P1 — Pending-booking RLS exposes the full booking row to eligible drivers

The `bookings` SELECT policy allows an approved, available driver in an active service city to select pending bookings in their operating city/state. PostgreSQL RLS filters rows; it does not restrict individual columns. The frontend's driver queue currently selects only a small subset, but a driver can make a direct API request for other columns permitted by table grants.

This is a concrete least-privilege gap, not merely a UI issue. Booking rows can contain customer identifiers, phone/contact information, pickup/destination details, and other operational or sensitive fields.

**Action:** replace broad pending-booking row access with a dispatch-safe projection. Options include a narrowly scoped security-invoker view with explicit columns and appropriate RLS, or a carefully reviewed RPC that returns only the fields a matching driver needs before accepting. Keep exact pickup/contact details hidden until the appropriate dispatch/acceptance stage. Test with separate customer, eligible-driver, ineligible-driver, and admin accounts.

### P1 — No verified Content Security Policy or security-header configuration

The inspected HTML head does not contain a CSP meta policy. Attempts to fetch root-level `_headers` and `_redirects` from the feature branch returned not found. This does not prove Cloudflare has no dashboard-level header configuration, but no version-controlled header policy was found at those paths.

**Action:** add and test a version-controlled Cloudflare Pages `_headers` policy (or verify an equivalent centrally managed policy) with a restrictive CSP tailored to actual dependencies. At minimum assess `default-src`, `script-src`, `connect-src` for Supabase and payment endpoints, `img-src`, `style-src`, `font-src`, `frame-src` for the map/payment integrations, `base-uri`, `object-src`, and `frame-ancestors`. Also set `X-Content-Type-Options: nosniff`, a suitable `Referrer-Policy`, and a restrictive `Permissions-Policy`. Do not blindly deploy a policy that breaks Supabase Realtime, Paystack checkout, or the map; test in preview first.

### P1 — Supabase SDK CDN dependency is not pinned to an exact version or integrity hash

The app loads `https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2`. The major-version selector can resolve to different minor/patch releases over time. There is no Subresource Integrity hash in the script tag.

**Action:** pin an exact reviewed SDK version, keep it updated through deliberate review, and use Subresource Integrity where the delivery model supports it. Alternatively vendor a reviewed build with a documented update process. Avoid silently changing runtime dependencies on every page load.

### P2 — Client-side validation is not sufficient for hostile requests

The frontend checks lengths for profile names, phone, review comments, safety reports, and passwords, and checks upload MIME/size. Direct API callers can bypass browser JavaScript. The database/RPC layer must independently enforce:
- String length and allowed values for booking routes, service type, city/state, phone, cancellation reason, chat body, reviews, and safety reports.
- Numeric bounds and finite values for fare, ratings, latitude, and longitude.
- File MIME, size, extension, and content validation on upload/review, not just the browser-provided `file.type`.
- Per-user rate limits for bookings, offers, chat, reviews, reports, uploads, and authentication.

**Action:** keep client checks for usability, but treat RPC constraints, database checks, Storage policies, and Edge Function validation as authoritative. Do not trust client-provided IDs, roles, verification status, fare totals, or payment status.

### P2 — Public profile-photo bucket reveals profile image URLs

The profile photo upload uses the `profile-photos` bucket and obtains a public URL. This means the uploaded image is intended to be publicly retrievable by URL. That may be acceptable for a profile avatar, but users should understand that the image is public and avoid uploading identity documents or private photos there.

**Action:** document avatar visibility and ensure the private driver-document bucket remains separate. Consider image re-encoding, size limits, metadata stripping, and moderation before making profile photos public.

### P2 — Live-location iframe and browser permissions need hardening

The map iframe is created from numeric coordinates and points to OpenStreetMap. It has a title, lazy loading, and a strict referrer policy, but no iframe sandbox attribute was observed. Geolocation requires a secure context and user permission, and browser backgrounding can pause updates.

**Action:** validate coordinates as finite numbers within latitude/longitude bounds and reject stale location values before constructing the map. Apply an appropriate iframe sandbox after confirming OpenStreetMap's required functionality. Use a restrictive `Permissions-Policy` and ensure location is shared only during the authorized active trip. The UI should continue to show the last-update age and must not imply a stale coordinate is live.

### P2 — Error details are sometimes surfaced directly to users

Several paths append Supabase error messages to visible status text. This can expose internal table/policy names or implementation details and can make the interface inconsistent. It is not automatically a vulnerability, but detailed provider errors should not be treated as safe user-facing copy.

**Action:** show clear generic user messages, preserve a correlation/reference ID, and log sanitized diagnostic categories for operators. Never log secrets, tokens, OTPs, full signed URLs, or sensitive document content.

### P2 — Admin actions and confidential data rely on server authorization, not dashboard visibility

The frontend hides or shows the admin dashboard based on an `admin_users` lookup, but client-side visibility is not authorization. The inspected RLS policies and admin RPC membership checks provide the actual boundary. Admin UI fetches safety-report descriptions, party IDs, document object paths, and verification notes.

**Action:** retain the server-side membership checks for every privileged RPC and table operation. Enforce least privilege for staff roles, log every sensitive document/report access and decision, and test requests made directly by a normal authenticated user. Avoid giving all support staff the same access as identity/safety reviewers.

### P3 — Third-party integrations expand the browser trust boundary

The frontend loads Supabase from jsDelivr and embeds OpenStreetMap. Payment checkout redirects to a provider authorization URL. These are expected integrations, but CSP, redirect validation, dependency pinning, and data minimization should account for them.

**Action:** maintain an explicit allow-list of external hosts and only navigate to a verified HTTPS payment URL returned by the trusted server-side checkout function. Never accept a payment URL or provider status from arbitrary query parameters.

## Recommended test plan (preview only)

1. Use disposable passenger, eligible driver, ineligible driver, and admin test accounts.
2. As an eligible driver, attempt a direct query for every column on a pending booking. Confirm only dispatch-approved fields are accessible.
3. Submit strings containing HTML-like markup in profile name, chat, review, route, and report fields. Confirm they render as text and never execute.
4. Attempt invalid enum values, oversized strings, negative/NaN/infinite fares, and out-of-range coordinates directly through API/RPC test calls. Confirm server-side rejection.
5. Attempt uploads with mismatched extension/MIME, oversized files, and non-image content disguised as an image in a safe test bucket. Confirm server-side enforcement.
6. Test CSP in a preview environment and confirm expected Supabase Realtime, Paystack, and OpenStreetMap behavior.
7. Test expired sessions, direct admin RPC calls as a normal user, and signed-document URL expiration.
8. Verify location access and retention behavior after trip completion, cancellation, logout, and browser backgrounding.

## Limitations

This is a static code and policy review, not a penetration test. No malicious payloads were executed, no direct cross-account requests were attempted, and no files were uploaded. The review did not inspect Cloudflare dashboard headers, CDN response headers, every Supabase Storage policy, Edge Function implementation, or all database constraints/functions. A missing root `_headers` file does not exclude dashboard-managed headers. Actual exploitability of each validation gap requires controlled preview tests.

## Overall assessment

**Status: Not ready for public launch until pending-booking column exposure is narrowed, security headers/CSP and SDK versioning are addressed, and server-side validation is tested.** The existing text-rendering patterns are a good foundation. No code, database, Storage, hosting, or production configuration was changed in this review.
