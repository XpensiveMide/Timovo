# TIMOVO — Read-Only Recovery and Security Snapshot
**Date:** 2026-12-09  
**Project:** `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only inventory. No database rows exported and no production changes made.

## Migration inventory

The connected Supabase migration listing returned **39 applied migration records**, spanning versions `20261206080843` through `20261207121935`. The latest recorded migration is `add_fare_snapshot_and_secure_payment_attempt_foundation`.

The migration names and versions are available from the live project migration listing, but the original SQL source for the full migration history is not present in the repository based on the previous repository audit. A migration history list is not a substitute for the SQL source files or a database backup.

## Edge Function inventory

The read-only Edge Function listing returned two active functions:

| Function | Status | Version | JWT verification |
|---|---:|---:|---|
| `paystack-webhook` | Active | 2 | Disabled |
| `trip-payment-checkout` | Active | 3 | Enabled |

The webhook's JWT verification being disabled is not, by itself, proof of a vulnerability: payment webhooks commonly authenticate using provider signatures. Its implementation must verify the Paystack signature and reject invalid/replayed events. Do not change or redeploy either function until the source is reviewed and a safe test plan exists.

## Current security advisor findings

A read-only security issue check returned a complete security check with these warning categories:

1. **Leaked-password protection disabled** — Supabase Auth is not currently checking new passwords against its compromised-password protection feature.
2. **17 SECURITY DEFINER functions executable by authenticated users** — the advisor flags these functions for review. This does not prove all 17 are exploitable; each function's body, caller authorization, and intended access model must be inspected before any permission change.

Examples flagged include admin review/verification functions and customer/driver trip lifecycle RPCs. These are operationally important. Blindly revoking EXECUTE or switching them to SECURITY INVOKER could break booking, driver availability, safety review, or trip workflows.

## Safe remediation order

1. Preserve a complete backup and prove an isolated restore first.
2. Inspect each flagged function definition and its authorization checks.
3. Map each RPC to the exact frontend workflow and intended caller.
4. Build a reviewed remediation plan with rollback SQL and tests.
5. Only then consider permission or function changes.
6. Enable leaked-password protection only after reviewing the current Auth configuration and confirming the change will not disrupt existing users.

## What this snapshot does not establish

- It is not a database dump.
- It does not contain Auth user records or Storage object bytes.
- It does not prove payment processing, refunds, payouts, or reconciliation are production-ready.
- It does not prove a restore has succeeded.
- It does not authorize changes to production.

**Status:** Read-only evidence captured. Full backup and restore remain launch blockers.
