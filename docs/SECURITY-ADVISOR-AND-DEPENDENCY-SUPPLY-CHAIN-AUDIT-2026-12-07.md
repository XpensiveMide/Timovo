# TIMOVO Security Advisor and Dependency Supply-Chain Audit — 2026-12-07

## Scope and method

Read-only review of the TIMOVO feature branch and connected Supabase project's security advisor output. No customer/driver rows were queried. No SQL, Auth, Storage, production configuration, or deployment changes were made.

Repository: `XpensiveMide/Timovo`  
Reviewed branch: `feature/timovo-live-trip-map`  
Reviewed client file: `index.html` (blob `b7e0b665fb33aa44dee80afb46208d005f4d6a39`)

## Findings

### P0 — Supabase leaked-password protection is disabled

The Supabase Security Advisor reported `auth_leaked_password_protection` as WARN: leaked-password protection is disabled. This means the Auth service is not currently checking proposed passwords against the compromised-password database. Enable it in Auth password/security settings after reviewing the setting and then verify with the advisor. This audit did not change the setting.

### P1 — 17 exposed SECURITY DEFINER RPCs are flagged for review

The Supabase Security Advisor reported 17 SECURITY DEFINER functions executable by the `authenticated` role. A separate read-only catalog query confirmed:
- The 17 advisor-flagged RPCs are not executable by `anon`.
- They are executable by `authenticated`.
- The inspected functions use an empty function-level search_path setting; this reduces search-path hijacking risk only when all object references are schema-qualified.
- Other SECURITY DEFINER trigger/helper functions were present but were not flagged as authenticated-callable by the advisor.

These are not automatically vulnerabilities: several are intended authenticated application RPCs, and previous code reviews noted membership/ownership checks in privileged functions. However, each callable function must be reviewed individually for actor identity, ownership, allowed state transitions, argument validation, row locking, and information returned. In particular, every admin RPC must verify current admin membership inside the function itself; client-side hiding is not authorization. Do not blanket-revoke these functions or change them to SECURITY INVOKER without tracing their call paths, because that could break core booking, safety, and onboarding flows.

### P1 — Supabase JS is loaded from a floating CDN major-version URL

The client currently loads:

`https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2`

This pins only the major version, not an exact tested release. The page does not specify Subresource Integrity. Root-level `package.json`, `package-lock.json`, `pnpm-lock.yaml`, and `yarn.lock` were not found on the reviewed branch, so there is no repository lockfile-based dependency inventory for this frontend. The external asset scan of `index.html` found the Supabase JS CDN as the external script; OpenStreetMap URLs are map links/embeds, not JavaScript dependencies.

Recommended before public launch:
1. Select and pin an exact tested `@supabase/supabase-js` version.
2. Prefer a reproducible build with a committed lockfile; if retaining CDN loading, pin the exact version and add a verified integrity strategy where supported.
3. Record direct and transitive dependency versions and run an automated vulnerability audit on the resolved dependency tree.
4. Retest signup, sign-in, refresh, sign-out, realtime, storage upload, booking, and RPC flows against that exact version before production rollout.

### P2 — No complete software bill of materials or vulnerability scan could be verified

Because no package manifest or lockfile was found, this review could not produce a reliable transitive dependency tree, SBOM, or npm audit result. This is a visibility and reproducibility gap, not evidence that a known vulnerable package is present.

## Required remediation and verification gates

- [ ] Enable Supabase leaked-password protection and confirm the security advisor warning clears.
- [ ] Review all 17 authenticated-callable SECURITY DEFINER RPCs individually; document the authorization predicate and allowed caller for each.
- [ ] Confirm every SECURITY DEFINER function has a safe search_path and schema-qualified references.
- [ ] Add a reproducible dependency manifest/lockfile or an equivalent exact-version CDN inventory.
- [ ] Pin the Supabase JS client to an exact tested version.
- [ ] Run a dependency vulnerability scan and record the date, tool, and result.
- [ ] Perform regression tests on a non-production environment before merging dependency or RPC changes.
- [ ] Re-run Supabase security advisors after approved remediation.

## Launch decision

**NO-GO for public launch at this stage.** The disabled leaked-password protection, the 17 privileged RPC review items, and the floating frontend dependency must be resolved and verified. This audit does not authorize production changes or launch.

## Verification boundary

This was a read-only audit. It did not change production settings, database objects, user data, source code, or deployment state. It does not claim that a full penetration test, SBOM, dependency vulnerability scan, or real-device test has been completed.
