# TIMOVO DEVELOPMENT-BRANCH CODE AND REPOSITORY REVIEW
**Date:** 9 December 2026  
**Status:** Read-only code review; no application code or runtime settings changed  
**Repository:** XpensiveMide/Timovo  
**Reviewed branch:** feature/timovo-live-trip-map  
**Production branch:** main — not modified

## 1. Scope and method

This review inspected the development-branch copies of:
- `index.html`
- `sw.js`
- `manifests.webmanifest`
- The presence/absence of `package.json` and `.github/workflows/`

The review was read-only. It did not execute the application, run browser tests, query or mutate Supabase, call payment providers, deploy a site, or change production settings. Findings below are limited to what was visible in the inspected repository files and earlier documented audits.

## 2. Repository shape

The inspected application is a static, single-page frontend centred on a large `index.html` file (approximately 94.9 KB at review time). The repository does not currently expose a `package.json` at the reviewed branch root, and no `.github/workflows/` directory was found at that path.

Implications:
- There is no confirmed Node-based build/test command to invoke from the repository root.
- A CI workflow should not be added by guessing a framework or installing a large toolchain.
- Begin with a small test harness only after choosing and documenting the supported runtime and test environment.
- Supabase remains an external runtime dependency; repository code alone cannot reproduce production data or services.

## 3. Confirmed findings

### Finding 1 — service worker is not registered
**Evidence:** The reviewed `index.html` contains no `serviceWorker` or `navigator.serviceWorker` registration call. A root-level `sw.js` exists.

**Impact:** The browser will not install or run this service worker from the inspected page. Its cache logic therefore does not currently provide offline support.

**Recommendation:** Do not enable it as part of a one-line patch. First define the intended offline behaviour, cache versioning, activation/cleanup, navigation fallback, network failure handling, and update strategy. Then add registration and test install/update/offline behaviour on iPhone Safari and Android Chrome.

### Finding 2 — service worker precache manifest filename does not match the actual file
**Evidence:** `sw.js` precaches `./manifest.webmanifest`, while the actual repository file is `manifests.webmanifest` (plural). The HTML manifest link points to the plural filename.

**Impact:** If the service worker is registered in its current form, its `cache.addAll()` install step is expected to fail when the nonexistent singular path is requested. This is a latent defect in the currently unregistered service worker.

**Recommendation:** Correct the filename as part of a tested service-worker lifecycle change. Do not register the current worker before fixing and testing its complete install path.

### Finding 3 — current service-worker caching strategy has no explicit update lifecycle
**Evidence:** The current worker uses a fixed cache name and returns a cache match before trying the network. No activation handler or old-cache cleanup is present in the inspected file.

**Impact:** If registered as-is, users may continue receiving cached assets after newer releases, and old cache versions are not explicitly cleaned up.

**Recommendation:** Design a versioned cache and deliberate navigation/asset strategy. Prefer network-first navigation with a safe fallback for the app shell; cache immutable/versioned assets only where appropriate. Test update prompts/refresh behaviour and rollback.

### Finding 4 — web app manifest has no declared icons
**Evidence:** The inspected `manifests.webmanifest` contains app name, short name, start URL, display mode, colours and description, but no icon entries.

**Impact:** Installability and home-screen presentation may be incomplete or inconsistent across browsers.

**Recommendation:** Add correctly sized, licensed TIMOVO icons and verify manifest requirements on target browsers before advertising installability. Do not use a placeholder or unrelated brand asset.

### Finding 5 — no root package manifest or visible CI workflow
**Evidence:** Fetching `package.json` returned not found; the repository path `.github/workflows/` was also not found.

**Impact:** There is no verified standard test command or automated CI gate at the inspected root. This does not prove there are no tests elsewhere in the repository or external automation; it means none were confirmed at these paths.

**Recommendation:** First establish a lightweight, explicit test setup compatible with the static frontend. Keep CI restricted to the development branch and ensure it has no production deployment credentials or deploy step.

## 4. Existing safeguards and limits

This inspection does not re-audit every JavaScript function, Supabase policy, payment endpoint, or production deployment. Refer to the separate database, payment, authentication, dispatch, privacy, safety, and frontend security reviews for those areas.

No claim is made that the app has passed end-to-end, accessibility, security, load, or mobile-device tests. The current repository review is not a substitute for a restore-tested backup or isolated Supabase environment.

## 5. Recommended first implementation — controlled PWA reliability repair

The lowest-risk first code task identified is a small, isolated PWA reliability change, but it must be delivered as one coherent unit rather than a quick filename edit.

Proposed scope:
1. Add real, correctly sized TIMOVO app icons and reference them in the manifest.
2. Correct the service-worker precache filename.
3. Implement cache versioning and activation cleanup.
4. Choose a safe navigation strategy and provide an intentional offline fallback.
5. Register the worker only after the worker and manifest are valid.
6. Add a visible, non-blocking update/reload path where appropriate.
7. Test first install, repeat visit, update, failed network, stale cache, and rollback on supported mobile browsers.

Safety constraints:
- No Supabase schema or data changes.
- No Auth, payment, Storage, or Edge Function changes.
- No real user or payment data in tests.
- No change to the production branch or deployment.
- Do not claim offline booking, live dispatch, payment, or emergency functionality. At most, the shell and selected static assets may be available offline.
- If tests reveal risk of stale app code or broken navigation, keep service-worker registration disabled until fixed.

## 6. Suggested test acceptance criteria

- Manifest URL returns successfully and all declared icons load.
- Service worker installs without a failed precache request.
- First online visit loads normally.
- Repeat visit follows the documented cache policy.
- A new version activates predictably and does not strand the user on stale HTML.
- Offline state displays a clear fallback and never reports an unsaved booking/message/payment as successful.
- Reconnection restores normal network behaviour.
- Browser storage/cache failure does not prevent ordinary online use.
- iPhone Safari and Android Chrome behaviour is documented; unsupported features degrade safely.

## 7. Review outcome

**Priority:** The service-worker/manifest mismatch is a confirmed latent defect, but the worker is currently unregistered in the inspected frontend. The mismatch is therefore not evidence that the live page is currently offline-broken; it is a defect that would block a safe registration.

**Recommended next step:** Prepare the PWA repair on the development branch only, with icon assets and a small test plan. Before enabling it, inspect the full current branch diff and test the behaviour in an isolated preview. Production remains untouched.

## 8. Change record

- Read-only files inspected: `index.html`, `sw.js`, `manifests.webmanifest`.
- Missing paths checked: `package.json`, `.github/workflows/`.
- Application code changed: **No**.
- Database or Supabase changed: **No**.
- Tests executed: **No**.
- Production branch/deployment changed: **No**.
