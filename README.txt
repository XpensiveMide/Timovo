# TIMOVO — Every Move, Elevated.

TIMOVO is a Nigerian mobility and delivery platform being built on one shared account and operating system. The initial market plan covers Ekiti, Lagos, Ondo and Abuja (FCT), with a staged, evidence-based rollout.

## Production architecture
- Front end: `index.html` and supporting static assets.
- Hosting and production delivery: **Cloudflare Pages** (`https://timovo.pages.dev`).
- Source control and CI: GitHub repository `XpensiveMide/Timovo`, default branch `main`.
- Backend: Supabase project `xgtqeoeuxlvqwyqyolki` (Postgres, Auth, Storage and database functions).
- Server-side AI endpoint: Cloudflare Pages Function under `functions/api/ai/chat.js` (uses configured Workers AI binding; never expose server secrets to browser code).

## Product scope
- Car ride-hailing with driver-set fares; passengers compare eligible offers and accept or decline.
- Motorcycle parcel delivery with sender/recipient details, rider assignment, status tracking and recipient PIN handover.
- Scheduled bookings, driver and vehicle verification, trip PINs, passenger-controlled trip sharing, safety reports and support workflows.
- Driver earnings and passenger rewards foundations are being expanded; do not treat a database foundation as an activated financial benefit.

## Safety and operating rules
- Existing accounts, bookings, messages and verification records must be preserved. Changes are upgrades, not destructive rebuilds.
- Only verified drivers, approved vehicles and approved city/service combinations may be assigned.
- City/service dispatch gates require evidence for local permits, insurance, rider/vehicle safety, support and other applicable requirements.
- A deployed website is not proof that a transport service is legally or operationally ready.
- Keep real payments, payouts, route-provider calls and courier operations disabled until their regulatory, privacy, security, billing and end-to-end checks are satisfied.
- Never create fake driver supply, trips, ratings, approvals, earnings or market availability.
- Driver-set fares are the intended model. Do not silently introduce passenger-first fare negotiation.
- Do not claim staffed 24/7 emergency response unless it is actually staffed and tested.

## Development and validation
- Keep schema changes in timestamped Supabase migrations under `supabase/migrations/`.
- Keep regression tests in `scripts/` and wire them into `.github/workflows/`.
- Validate SQL migrations against the connected Supabase project and verify resulting definitions/data safely.
- Validate frontend changes with the GitHub Actions workflow and Cloudflare Pages deployment status.
- Do not use Netlify for TIMOVO.
- Do not place credentials, service-role keys, Paystack secrets or private customer data in source control.

## Current readiness
The production project has a launch-readiness control and server-side city/service dispatch enforcement. The current compliance register has no reviewed city/service approvals; therefore new driver offers and first assignments remain blocked until authorised administrators record genuine evidence. Public launch remains **NO-GO** until legal, driver/vehicle, insurance, payment, route, support and incident-response gates are independently satisfied.

See:
- `docs/TIMOVO_PRODUCT_ROADMAP.md`
- `docs/market-research-launch-readiness-2026-12-23.md`
- `docs/OPERATIONS_READINESS.md`
