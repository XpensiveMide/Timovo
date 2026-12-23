# TIMOVO Cloudflare Pages recovery baseline

Read-only snapshot captured on 2026-12-23 from the connected Cloudflare account. This file records configuration observations only; it does not contain API tokens, secret values, customer data, or deployment artifacts.

## Pages project

- Project: `timovo`
- Default hostname: `timovo.pages.dev`
- Connected repository: `XpensiveMide/Timovo`
- Production branch: `main`
- Git deployments: enabled
- Production deployments: enabled
- Preview branch mode: custom allow-list
- Build command: empty
- Build output directory: empty
- Root directory: repository root
- Build caching: disabled
- Compatibility date: `2026-12-11`
- Compatibility flags: none
- Pages Functions: enabled
- Custom domains: none returned by the Pages custom-domain listing; `timovo.pages.dev` is the default hostname.

## Deployment configuration

- Production environment variable entries returned by the project API: none.
- Preview environment variable entries returned by the project API: none.
- AI binding configuration: present as an empty configuration object.
- No environment variable values or secret material were returned or copied.

An empty environment-variable listing is only the API's current Pages project configuration response. It is not proof that credentials are not stored in other Cloudflare products, GitHub Actions, or Supabase.

## Latest observed deployments

- Latest successful production deployment:
  - Deployment: `0997b71f-b97b-48ef-91ed-36c99006766c`
  - Branch: `main`
  - Commit: `57201376513c43c2037a1d704d11751e10a5a4b0`
  - Commit message: `Correct trip-share security contract assertion`
  - Created: `2026-12-23T09:10:26Z`
  - Result: successful.
- Latest recovery-branch preview attempt:
  - Commit: `ec6d2c6ab834628f7353c4c3fd86802892e3475f`
  - Result: skipped by the Pages custom preview-branch configuration (`branch_config`).
  - It did not replace production.

## Recovery limitations

- This is not a Cloudflare account export.
- It does not include account-level DNS, zone settings, access policies, Pages deployment artifacts, or secret values.
- Reconstructing secrets requires independently retained values; Cloudflare APIs do not provide a safe export of existing secret values.
- Do not change the production branch, build settings, domains, or environment variables as part of recovery capture.
