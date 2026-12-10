# TIMOVO — live Supabase advisor triage recheck

**Date:** 8 December 2026  
**Project:** `Timovo` (`xgtqeoeuxlvqwyqyolki`), PostgreSQL 17.12, `eu-west-1`  
**Scope:** Read-only live Supabase Security / Performance / Health issue scan.  
**Branch:** `feature/timovo-live-trip-map`  
**Production safety:** No settings, database objects, user records, policies, functions, secrets or deployments were changed.

## Executive result

The live project reports **no critical findings** in the current advisor scan. It reports three warning categories:

1. Leaked-password protection disabled (one Auth setting).
2. Authenticated execution of SECURITY DEFINER RPCs (17 functions).
3. Multiple permissive SELECT policies (four tables).

The Security, Performance and Health checks all returned `complete`. The Health scan returned no warnings. The Performance scan's warning is the same four-table multiple-policy finding listed by Security; it is not a separate fifth issue.

**This is not a launch clearance.** The project still has previously documented P0/P1 release gates involving database default privileges, backup/restore proof, dispatch concurrency, exact vehicle approval/binding, payment finalization, account abuse controls and trip safety.

## Findings and safe interpretation

### A1 — Leaked-password protection is disabled

Supabase Auth's compromised-password check is currently disabled. This is a real security-hardening gap, not evidence that an account is compromised.

**Recommended action:** enable the setting after confirming the current Supabase Auth documentation and testing password signup/change/recovery behavior. This is a dashboard setting change and was intentionally not performed during this read-only audit.

### A2 — Seventeen SECURITY DEFINER functions are executable by authenticated users

The advisor flags these RPCs because signed-in users can invoke them through the Data API. The set includes admin operations, customer booking operations, driver operations, trip profile/reputation reads, reviews and safety reporting.

This warning is **not by itself proof of unauthorized access**. Several RPCs are intentionally user-facing operations and prior code review found that the reviewed SECURITY DEFINER routines derive identity from `auth.uid()`, perform ownership/participant checks or verify membership in `admin_users`, and use a fixed empty search path. Nevertheless, each function must retain a documented authorization test. Do not blindly revoke EXECUTE from every function: that can break legitimate booking, cancellation, driver, review and safety-report flows.

**Recommended action:** maintain a function-by-function allowlist with caller role, authorization predicate, expected data scope and negative cross-account tests. Revoke EXECUTE from PUBLIC/anon where not required, and keep admin RPCs protected by a server-side admin membership check. Re-run advisors after any ACL changes.

### A3 — Multiple permissive SELECT policies on four tables

The advisor identifies overlapping authenticated SELECT policies on:

- `admin_users`: own-admin-record / own-membership checks.
- `driver_verification_documents`: admin access / driver's own documents.
- `trip_reviews`: admin, reviewee and reviewer access.
- `trip_safety_reports`: admin and reporter access.

PostgreSQL permissive policies are combined with OR semantics. Multiple policies can be intentional when distinct audiences need different row scopes; the warning is a prompt to verify the combined result, not proof of a bypass.

**Recommended action:** test each table with at least three identities (unrelated user, record owner/participant, admin) and verify the exact rows visible. Consolidate only where it improves clarity without changing the intended access model. Never remove an owner or admin path without a tested replacement.

## Live scan summary

| Scan | Result |
|---|---|
| Critical findings | 0 |
| Security warning categories | 3 |
| Leaked-password protection | Disabled |
| SECURITY DEFINER RPCs flagged | 17 |
| Tables with multiple permissive SELECT policies | 4 |
| Health warnings | 0 |
| Advisor check execution | Security, Performance and Health all complete |

The four multiple-policy warnings appear in both Security and Performance categories in the tool output; they refer to the same four tables.

## Required order

1. Preserve the existing accounts and records. Complete the previously documented full database + Storage backup, checksums, encrypted offsite copy and isolated restore proof before production DDL or policy changes.
2. Enable and test leaked-password protection through the Auth settings after reviewing current platform behavior.
3. Keep the SECURITY DEFINER RPCs individually reviewed; do not apply blanket revocations. Add automated positive and negative authorization tests for every exposed function.
4. Verify the four SELECT-policy combinations using separate customer, driver, reporter/reviewee and administrator test identities.
5. Re-run the live advisor scan after approved fixes and update the release gate record.
6. Keep public dispatch and live payments disabled until the broader release roadmap is satisfied.

## Limitations

This scan reports current Supabase advisor output only. It does not prove that every application path is safe, that all external services are monitored, that no abuse has occurred, or that backup/restore is complete. It does not replace manual code review, RLS tests, integration tests or a production restore exercise.

**Outcome:** read-only recheck complete; no production changes. Public launch remains **NO-GO**.
