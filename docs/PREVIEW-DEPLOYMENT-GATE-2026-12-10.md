# TIMOVO Preview Deployment Gate — 2026-12-10

- Cloudflare Pages production branch remains `main`.
- Production deployments remain enabled and unchanged.
- Preview deployments are enabled only for `feature/timovo-live-trip-map`.
- This branch is for review/testing and must not be treated as production.
- No Supabase schema, RLS policy, booking, driver, payment, location, or secret was changed by enabling the preview configuration.
- Review the preview on a phone before merging any application changes.
- A successful preview deployment is not proof that booking, payment, dispatch, messaging, or trip safety workflows pass end-to-end tests.
