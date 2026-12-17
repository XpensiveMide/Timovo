# TIMOVO web-push backend contract (draft)

This document describes the prerequisite database contract for
`manage-push-subscription`. The function is source-only and is **not deployed**.
It cannot work until the table and secrets below are deliberately configured.

## Storage contract

Create `public.push_subscriptions` with:

- `id uuid primary key default gen_random_uuid()`
- `user_id uuid not null references auth.users(id) on delete cascade`
- `endpoint text not null`
- `endpoint_hash text not null unique` (SHA-256 hex of endpoint)
- `p256dh text not null`
- `auth text not null`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Enable RLS. Do not grant `anon` or `authenticated` direct table access and do
not add client policies: only the Edge Function's service-role client accesses
subscription material. The function authenticates the caller with Supabase Auth
first and always scopes deletion to the verified `auth.users.id`. The endpoint,
`p256dh`, and `auth` values must never be returned to the browser after storage.

## Endpoint contract

Authenticated POST to `/functions/v1/manage-push-subscription`:

- `{ action: "subscribe", subscription: PushSubscriptionJSON }`
- `{ action: "unsubscribe", endpoint: string }`

The function validates the JWT with `auth.getUser`, accepts HTTPS endpoints
only, hashes endpoints for uniqueness, returns generic errors, and never logs
subscription material. CORS is limited to the known TIMOVO web origins.

Registration also rejects URL credentials, non-HTTPS schemes, non-standard
ports, IP-literal hosts (including alternate numeric IPv4 forms normalized by
the URL parser), and local/private-style hostnames such as `.local`, `.lan`,
`.corp`, `.intranet`, and `home.arpa`. Automated tests cover loopback, RFC1918,
unspecified, and unique-local IPv6 examples. This is defense in depth, not a
complete SSRF boundary: DNS can resolve public-looking names to private
addresses. The future sender must enforce outbound egress restrictions, disable
redirects, and connect only to approved public push-service hosts.


## Required server configuration (not set)

- Existing Supabase URL, anon key, and service-role key are read only from the
  Edge Function environment.
- A later sender will additionally require private VAPID key material and a
  VAPID subject. Those values must be set as Supabase Function secrets, never
  committed to Git or embedded in client code.

## Remaining release gates

1. Generate and verify the SQL migration through the Supabase CLI workflow;
   do not apply it directly to production as part of this draft.
2. Review RLS, grants, unique constraints, and delete-on-user-removal behavior.
3. Add a VAPID-based sender with pinned dependencies, strict event allow-list,
   payload minimization, expiry handling, and per-subscription failure cleanup.
4. Add an explicit in-app opt-in action; permission must only be requested after
   a user gesture and only when the user chooses to enable notifications.
5. Test on an installed iPhone Home Screen web app and a desktop browser.
6. Deploy only after review and explicit production approval.

No database objects, secrets, active Edge Functions, or production deployments
were changed by this draft.

## Sender policy and implementation gate

The source-only policy helper is at
`supabase/functions/push-notification-policy.ts`. It accepts only the
four fixed event types already understood by the service worker and returns
fixed, generic wording plus the local route `./`. Unknown event types receive
a generic fallback. Caller-supplied titles, bodies, URLs, passenger names,
pickup addresses, phone numbers, and trip details are never copied into the
payload.

Automated tests live in
`supabase/functions/push-notification-policy_test.ts` and run in the push
subscription workflow.

The sender is intentionally not implemented or deployed yet. Before selecting
a Web Push crypto library, review its maintenance, security history, runtime
compatibility, RFC 8291/RFC 8292 behavior, and test coverage. Do not assume a
Node-only `web-push` package is suitable for Deno Edge Functions. Private VAPID
material must remain in Supabase Function secrets. The sender must use short
TTL, generic allow-listed event payloads, remove permanently expired
subscriptions after 404/410 responses, and avoid logging endpoints or key
material.

A future send endpoint must not accept arbitrary user-supplied recipient IDs
or notification content. It should be invoked only by a trusted server-side
workflow after verifying the triggering event and authorized recipient.
