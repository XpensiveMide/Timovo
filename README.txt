# TIMOVO

**Every Move, Elevated.**

TIMOVO is a Nigeria-focused mobility and logistics platform being developed for passenger rides, express delivery and broader transport services.

## Project links

- Live website: https://timovo.pages.dev/
- GitHub repository: https://github.com/XpensiveMide/Timovo
- Current development work: [Pull request #5](https://github.com/XpensiveMide/Timovo/pull/5)

## Current platform architecture

- **Frontend and hosting:** Cloudflare Pages, connected to this GitHub repository. The production branch is `main`.
- **Backend:** Supabase (authentication, PostgreSQL database, row-level security, storage and realtime features).
- **AI endpoint:** Cloudflare Pages Functions under `functions/api/ai/`.
- **Payments:** Paystack integration work is present; payment and refund release checks remain separate from the ride-discovery feature.
- **Main application:** `index.html` contains the current web application and its client-side workflows.
- **Database migrations:** `supabase/migrations/`.
- **Edge Functions:** `supabase/functions/`.
- **Operational and security documentation:** `docs/`.

## Existing application capabilities

The current application includes customer and driver account workflows, driver onboarding and approval, vehicle/document checks, passenger bookings, driver-set fare offers, booking acceptance and reservation, trip status updates, trip chat, notifications and assigned-trip location sharing.

Availability of a feature in the code does not by itself mean every end-to-end scenario has passed production testing. Driver onboarding, dispatch, payments, identity checks, communications and safety workflows have separate operational and release requirements.

## Current development branch: nearby-driver discovery

Pull request #5 proposes:

- A passenger nearby-driver map and list.
- Approximate driver positions for privacy.
- Presence limited to approved and available drivers with approved vehicles.
- Server-stamped freshness and stale-location filtering.
- A fair-fare guide based on comparable completed trips, shown only when sufficient local data exists.

**Important:** this feature is not merged into `main`. Its SQL migration has not been applied to the production database. The Cloudflare preview is visual-only and has client-side guards that block database, RPC, storage and authentication/session access because the preview shares the production Supabase configuration. Do not enter account details into a preview deployment.

## Release and safety boundaries

- Do not merge development pull requests or apply migrations to production without explicit release approval.
- Do not use the EquipMarket Supabase project for TIMOVO testing.
- Do not use production customer, driver, booking, identity, payment or location data in test fixtures.
- Full integration testing requires an isolated Supabase staging environment with synthetic accounts and records.
- Review RLS policies, RPC authorization, storage access, GPS permission denial, stale-location expiry, dispatch regressions and payment test-mode behaviour before release.
- Supabase Auth leaked-password protection is a known pre-launch setting that still needs attention.
- A successful Cloudflare build confirms deployment packaging, not browser runtime behaviour or complete backend integration.

## Local development and test notes

There is no `package.json` build pipeline at the repository root. The main HTML application is deployed as a static Cloudflare Pages asset with Pages Functions where configured.

Useful checks and supporting material:

- `scripts/check_inline_js.py` and `.github/workflows/inline-js-syntax.yml` — inline JavaScript syntax check.
- `docs/STAGING_RELEASE_TEST_PLAN.md` — staging and release validation.
- `docs/MIGRATION_CHAIN_TEST_BLOCKERS.md` — why a faithful schema-only baseline and isolated Supabase environment are required.
- `docs/PRODUCTION_SECURITY_AUDIT_2026-12-10.md` — production security review notes.
- `docs/live-driver-discovery-fair-fares.md` — nearby-driver discovery and fair-fare implementation notes.

## Costs and operations

The live website may remain available while account, hosting or database plan limits affect deployments and development resources. Maps, messaging/SMS, payment processing, domain registration, regulatory compliance, insurance and production-scale infrastructure can incur costs. Free tiers are useful for careful development but do not guarantee zero operating costs.

---

**Project principle:** improve the existing TIMOVO platform without destroying working accounts, bookings, driver records, payment history or security controls.
