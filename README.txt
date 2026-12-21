# TIMOVO — Every Move, Elevated

TIMOVO is one connected mobility and delivery platform being developed for Nigeria. The product is intended to connect passengers, drivers, dispatch, safety, payments, support and administration through one account system and one shared platform.

## Project stack

- **Application:** the existing web/PWA application in `index.html`.
- **Source control:** GitHub — [XpensiveMide/Timovo](https://github.com/XpensiveMide/Timovo).
- **Hosting and edge functions:** Cloudflare Pages and Pages Functions.
- **Database, authentication, storage and realtime:** Supabase.
- **Payments:** Paystack integration remains in test mode until the complete checkout, webhook, refund and reconciliation path is verified and the owner explicitly approves live mode.

Do not deploy this project through Netlify. Do not create a second project or replace the existing production accounts and data.

## Product rules

- Drivers set their own route prices.
- Passengers compare available driver-set prices and accept or decline; passengers do not bid or counteroffer.
- Only verified drivers with currently approved vehicles may go online, receive dispatch opportunities or start trips.
- The app must show real service availability by town. A recruitment location is not automatically a live ride location.
- AI can prepare a journey request, but the passenger must review and submit it. AI must not invent drivers, prices, routes, availability or booking confirmations.
- Safety, privacy, consent and human support take priority over growth.

The current front-end driver-offer flow submits a driver-entered quote. The live database acceptance function uses the original driver quote as the agreed fare; legacy counteroffer RPCs are not executable by client roles, and a database trigger clears counterfare fields.

## Current platform capabilities

The current repository includes substantial work for passenger and driver dashboards, booking and dispatch, driver and vehicle verification, scheduled bookings, trip lifecycle controls, pickup PINs, trip safety reports, trusted contacts, consent-based live-trip sharing, payment status visibility, AI-assisted journey drafting and administrative tools.

These are implementation records, not proof that every workflow has passed a complete hosted end-to-end test. Consult [the product roadmap](docs/TIMOVO_PRODUCT_ROADMAP.md), [the staging release test plan](docs/STAGING_RELEASE_TEST_PLAN.md), and [the live security hardening register](docs/SECURITY_HARDENING_REGISTER.md) for implemented scope, gaps and release gates.

## Development and safety rules

- Preserve existing accounts, profiles, bookings, driver applications, verification records and operational data. Changes are upgrades, not destructive rebuilds.
- The owner currently has no development budget. Use existing free resources and synthetic/local tests; do not introduce paid dependencies or subscriptions.
- Keep production data, production secrets and production configuration untouched during development and validation.
- Do not deploy, apply production migrations, enable live payments, or merge release changes without explicit owner approval.
- Do not invent drivers, trips, ratings, verification approvals, earnings or service coverage.
- Do not claim a local synthetic test proves hosted production readiness.

## Launch standard

TIMOVO is not ready for public ride operations merely because the application loads. Launch requires an integrated passenger-to-driver test, verified driver and vehicle eligibility, real available driver supply in each activated town, reliable dispatch and trip completion, tested safety/support procedures, and verified payment/refund/reconciliation behavior. See the roadmap's **Integrated platform delivery gate**.

The objective is one complete, dependable platform—not disconnected feature demos.
