# TIMOVO

**Every Move, Elevated.**

TIMOVO is an ongoing transportation-platform project. This repository contains the current application—not a disposable front-end prototype.

## Project source and deployment

- **GitHub repository:** [XpensiveMide/Timovo](https://github.com/XpensiveMide/Timovo)
- **Hosting target:** Cloudflare Pages
- **Cloudflare configuration:** `wrangler.toml`
- **Pages build output directory:** `.` (repository root)
- **Application entry point:** `index.html`

The repository is configured for the existing TIMOVO Cloudflare Pages workflow. Do not create a replacement Netlify site or a new repository as part of routine development.

## Existing backend

TIMOVO uses its existing Supabase project for application authentication, database records, and Storage. Preserve the existing project and data. Do not create a replacement Supabase project or run production migrations simply to follow this README.

Database changes belong in reviewed migrations under `supabase/migrations/`. Keep access controlled with Row Level Security and least-privilege policies. Never commit service-role keys, database passwords, payment secrets, or other credentials to the repository or browser code.

## Development and release safety

1. Work on a dedicated Git branch.
2. Keep changes narrowly scoped and review the diff before merging.
3. Run the relevant repository checks and inspect their results.
4. Treat production Supabase data and the live Cloudflare Pages deployment as protected.
5. Do not merge or deploy a change that affects production until it has been reviewed and explicitly approved.
6. Test account-specific behavior with synthetic/test accounts where possible. Never expose real user data or credentials in logs, issues, or pull requests.

A successful automated check is not proof that a change works on every real device or account. Verify important user flows in a safe test environment before release.

## Product direction

TIMOVO is being built as a transportation and mobility platform for Nigeria, with the longer-term goal of broader coverage. The product direction includes passenger rides and bike delivery, with driver-set route pricing. Preserve existing working accounts, listings, bookings, messages, verification, and backend data when improving the application: **upgrade, do not destroy**.

## Important

This project is under active development. Feature availability, payment activation, operational readiness, regulatory requirements, and deployment settings must be verified from the current application and service dashboards. Do not treat a prototype or a passing test as authorization to begin public operations.
