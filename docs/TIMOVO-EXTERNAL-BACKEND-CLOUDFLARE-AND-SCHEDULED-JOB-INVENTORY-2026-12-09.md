# TIMOVO external backend, Cloudflare runtime, and scheduled-job inventory

Date: 2026-12-09  
Project: `xgtqeoeuxlvqwyqyolki`  
Repository branch inspected: `feature/timovo-live-trip-map`  
Scope: read-only inventory; no runtime or database changes

## Executive result

The connected Cloudflare account and the current TIMOVO repository show no additional deployed backend caller that could be added to the known Supabase service-role inventory.

The evidence found:
- Cloudflare account Worker Scripts list returned an empty list.
- Cloudflare Pages project `timovo` reports `uses_functions=false`; its current deployment environment-variable map is empty.
- The isolated Pages project `timovo-preview` also reports `uses_functions=false`; its deployment environment-variable map is empty. It serves only the `prelaunch/` path from the feature branch.
- The feature branch repository has no `supabase/functions/` directory. The `supabase/` directory contains `drafts/` and `migrations/`.
- The inspected `index.html` uses a browser-side Supabase client with `SUPABASE_URL` and `SUPABASE_KEY`; no service-role key identifier or secret-key identifier was found in that file.
- The inspected root listing showed no `.github/` directory, Wrangler config, package manifest, or separate worker source entry.
- Read-only database checks found no `cron.job`, `net.http_request_queue`, or `net._http_response` relation in this project. This means no pg_cron job catalogue or pg_net HTTP queue was available to inspect at those standard relation names. It does not prove that no external scheduler exists.

The only confirmed deployed service-role consumers remain the two Supabase Edge Functions documented in the companion caller inventory.

## Cloudflare account and Pages evidence

Connected account:
- One account was returned by the connected Cloudflare account listing.

Standalone Workers:
- `GET /accounts/{account_id}/workers/scripts` returned an empty result list.

TIMOVO Pages project:
- Name: `timovo`
- Production branch: `main`
- Latest deployment commit at inspection: `a6c4394ef7be90066e49d4ea028114e81af91019`
- `uses_functions=false`
- Deployment `env_vars` map: empty
- Project preview/production environment variable configuration: null

TIMOVO isolated preview Pages project:
- Name: `timovo-preview`
- Production branch: `feature/timovo-live-trip-map`
- Root directory: `prelaunch`
- Path include: `prelaunch/**`
- `uses_functions=false`
- Deployment `env_vars` map: empty
- Preview/production environment variable configuration: null
- Deployments are disabled in its project settings.

The Cloudflare API metadata did not expose any TIMOVO Pages environment variable names or values because the maps were empty. No secret values were requested or retrieved.

## Repository evidence

Inspected the feature branch root listing, `supabase/` directory listing, `README.txt`, and `index.html`.

- `supabase/` contains `drafts/` and `migrations/`, but no checked-in Edge Function source directory.
- `index.html` creates a browser-side Supabase client from `SUPABASE_URL` and `SUPABASE_KEY`. This browser key must remain the publishable/legacy anon key, never a secret or service-role key.
- No service-role key identifier appeared in the inspected frontend HTML.
- The root listing did not show a Wrangler config, package manifest, or `.github/` automation directory.

GitHub code search returned no matches for `SUPABASE_SERVICE_ROLE_KEY`, `service_role createClient`, or `service_role supabase`. GitHub code search may not index every branch or every file, so this is supporting evidence, not a complete repository-wide proof.

## Database scheduler and HTTP-hook evidence

Read-only SQL checks:
- `to_regclass('cron.job')` returned NULL.
- `to_regclass('net.http_request_queue')` returned NULL.
- `to_regclass('net._http_response')` returned NULL.
- The project had 30 non-internal triggers at inspection.
- A narrow search of function source for `net.http_post`, `http_post`, and `http_get` returned only the platform helper `extensions.grant_pg_net_access`, not an application HTTP-dispatch function.

These checks reduce the likelihood of a database-scheduled HTTP caller in the inspected project, but do not enumerate external cron services, provider dashboards, or processes running outside Supabase.

## Current service-role caller inventory

| Caller | Status | Confirmed operations |
|---|---|---|
| `trip-payment-checkout` | Active Supabase Edge Function, JWT enabled | bookings SELECT; trip_payment_attempts SELECT/INSERT/UPDATE |
| `paystack-webhook` | Active Supabase Edge Function, JWT disabled with provider signature verification | trip_payment_attempts SELECT/UPDATE |
| Cloudflare standalone Worker | No scripts listed | No caller found |
| TIMOVO Pages Functions | `uses_functions=false` | No caller found |
| TIMOVO browser frontend | Static HTML | Uses browser Supabase key; must not use service-role/secret key |
| Supabase pg_cron / pg_net HTTP queue | Standard relations absent | No scheduled DB HTTP caller found |

## Important key-migration planning note

Current Supabase documentation says the legacy `anon` and `service_role` API keys are being deprecated in early 2027, with publishable and secret API keys as replacements. The new secret keys still bypass RLS and must remain backend-only. Supabase recommends migrating each backend consumer individually, confirming usage, and deactivating legacy keys only after no remaining callers depend on them.

TIMOVO's two deployed Edge Functions currently read `SUPABASE_SERVICE_ROLE_KEY`. This is not an immediate outage or proof of compromise. Add a separate planned migration task before the deprecation window:
1. Create/confirm a dedicated Supabase secret key for the backend payment service.
2. Verify the new secret-key environment variable is available to both Edge Functions.
3. Migrate one function at a time in an isolated environment.
4. Run payment checkout, webhook signature, transaction verification, replay, idempotency, and cross-user ownership tests.
5. Check key last-used indicators and logs before considering legacy-key deactivation.
6. Keep the browser app on a publishable key and never copy the backend secret into `index.html`.

Do not rotate, deactivate, or replace any production key as part of this review.

## Limits and remaining unknowns

- The connected Cloudflare account is the only Cloudflare account visible in this review. Other Cloudflare accounts or providers were not inspected.
- No credentials were read from Cloudflare or Supabase secrets stores.
- No third-party cron, monitoring, accounting, analytics, admin workstation, developer machine, CI provider, or backup service can be ruled out by these checks.
- GitHub search index coverage is not guaranteed for every feature-branch file.
- The standard pg_cron/pg_net relations were absent; this does not rule out external schedulers.
- The repository does not contain the deployed Edge Function source under `supabase/functions/`; the live function source was retrieved directly from Supabase and reviewed separately.

## Recommendation

The known service-role caller inventory is now sufficiently mapped to draft a narrow future-table default-ACL test, but not to narrow existing table grants or deactivate the legacy key.

Before applying the future-table default change:
- Ask the project owner/developer to identify any external admin or operational scripts that use a Supabase backend key.
- Confirm that all future table creation migrations run as `postgres`.
- Test the proposed default ACL in an isolated restored database.
- Explicitly grant only the minimum service_role operations needed on every new table.
- Preserve existing payment flows and all current table grants until complete regression testing and backup/restore gates pass.

## Change record

Read-only inspection only. No Cloudflare project settings, variables, secrets, Worker scripts, Pages deployments, Supabase functions, database schema, grants, RLS policies, Auth settings, Storage objects, API keys, or production configuration were changed.
