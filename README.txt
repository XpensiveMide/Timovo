# TIMOVO

**Every Move, Elevated.**

TIMOVO is an evolving transportation and delivery platform being built in this repository. The project is intended to grow into a Nigeria-wide service for passenger rides and deliveries, with additional services introduced as they are implemented and tested.

## Project structure

- `index.html` — application interface and client-side application logic.
- `manifest.webmanifest` — installable web-app metadata.
- `sw.js` — service-worker behavior.
- `wrangler.toml` — Cloudflare Pages project configuration.
- `supabase/` — database migrations and Supabase-related project assets.
- `scripts/` — automated regression and validation scripts.
- `.github/workflows/` — GitHub Actions validation workflows.

## Current platform

- **Source control:** GitHub repository `XpensiveMide/Timovo`.
- **Web hosting:** Cloudflare Pages. The repository's `wrangler.toml` sets the Pages build output directory to the repository root (`.`).
- **Backend services:** Supabase for authentication, database, storage and related application services.
- **Payments:** payment integration and activation must be tested in the provider's approved environment before any live transactions are accepted.

Do not create a replacement repository or a new Supabase project as a setup step. This is the existing TIMOVO codebase and its connected services.

## Development and release safety

1. Make changes on a feature branch and open a pull request against `main`.
2. Review the code diff and wait for the relevant automated checks to pass.
3. Test changes in an isolated or preview environment where available.
4. Merge and deploy only after the change has been reviewed and approved.
5. Never commit API keys, service-role keys, database passwords, access tokens, or other secrets. Store secrets in the appropriate GitHub or Cloudflare secret settings.
6. Treat migrations, authentication, booking/dispatch, driver verification, storage permissions, location sharing and payment flows as security-sensitive. Test authorization and failure cases before production use.

A passing automated test does not replace testing the real user journey on supported devices. Do not assume a feature is production-ready solely because it appears in the interface.

## Costs and operational readiness

Some services may incur costs, including maps/geocoding, SMS or phone verification, payment processing, app-store distribution, custom domains, insurance, regulatory compliance and production-scale infrastructure. Free tiers can support development, but do not guarantee that operating the service will remain free.

Before public operations, complete the required security, privacy, driver and vehicle verification, safety, payment, regulatory and operational reviews for the markets in which TIMOVO will operate.
