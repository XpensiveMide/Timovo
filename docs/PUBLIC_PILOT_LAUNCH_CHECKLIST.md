# TIMOVO public pilot launch gates

This checklist separates public discovery and driver recruitment from live ride dispatch. A successful static-site build is not proof that account, booking, payment or dispatch workflows are ready.

## Two-stage rollout

### Stage 1 — Public discovery and driver recruitment
- Explain rides, deliveries, driver-set fares, safety and the driver opportunity clearly.
- Accept driver interest/applications without promising guaranteed earnings, instant approval or available trips.
- State clearly that applications may be received nationwide, while dispatch is enabled only in activated service areas.
- Preserve all existing founder, admin and passenger accounts and their data.

### Stage 2 — Local operating pilot
- Verify passenger sign-in, profile persistence, booking, offer acceptance/decline, cancellation and trip history.
- Verify driver application, vehicle details, identity/licence/vehicle documents and admin decisions.
- Require approved drivers, current documents, verified vehicles and availability before dispatch.
- Keep the driver's final fare; passenger explicitly accepts or declines.
- Verify trip PIN, active-trip sharing, trusted contacts, reporting and support.
- Verify iPhone photo/document picker and persistence on a real device.
- Verify Express/Logistics proof-of-delivery uploads and participant-only retrieval before enabling delivery operations.

## Candidate verification — 18 December 2026

- Candidate branch: `release/launch-candidate`.
- Candidate commit: `d7eb4c2d55a22e3cbda9b97b67280bf6d6896e28`.
- Eight GitHub Actions checks passed on this exact commit: profile/passenger regression, Paystack refund SQL, driver onboarding, push-subscription validation, inline JavaScript syntax, dashboard UX, backup-helper validation and targeted isolated Supabase schema replay.
- The isolated replay used read-only inspection/export from the live source and a disposable local Supabase stack. It restored the application schema, replayed the reconciled migration subset and passed targeted checks for booking expiry, driver-document security, vehicle/dispatch mapping, Express/Logistics delivery protections, workspace boundaries, driver-location privacy, driver-set fare permissions, admin/profile ACLs, local Auth/TOTP MFA and private Storage access.
- This replay did not migrate or write to the live TIMOVO project.
- Profile-photo regression tests cover synthetic upload, database URL persistence/fresh read and rejection of another user's upload. These are automated tests, not real iPhone sign-off.
- Candidate photo preparation converts HEIC/HEIF and compresses oversized JPEG/PNG/WebP images for the 5 MB upload limit. Real iPhone refresh and re-login testing remains outstanding.
- Backup helper tests cover offline archive integrity and filtered SQL export validation only. They do not prove complete project recovery, including Auth users/passwords/MFA/sessions and Storage bytes/settings.

## Remaining operating-pilot gates

| Gate | Current status | Required evidence |
|---|---|---|
| Profile photo | Automated regression passed; real-device test pending | On an isolated test account, upload on iPhone, refresh, sign out/in and confirm the same photo remains. |
| Driver onboarding | Automated validation and isolated schema checks passed; real device flow pending | Submit test application and private documents; verify admin review and status transitions. |
| Dispatch lifecycle | Targeted schema/regression checks passed; full device journey pending | Test booking, driver quote, passenger accept/decline, pickup PIN, completion and cancellation using isolated accounts. |
| Express/Logistics | Targeted schema replay passed; real device proof upload pending | Upload proof, read it back and confirm only authorized participants/admins can retrieve it. |
| Push notifications | Subscription checks passed; real delivery not verified | Confirm a real device receives an expected event notification. |
| Payments | Live payments locked | Complete Paystack test-mode checkout, webhook signature/idempotency, reconciliation and refund round-trip. |
| Backup/recovery | Blocked; not approved | Prove isolated recovery of database, supported Auth data, Storage settings/policies and object bytes with count/hash checks. Do not set `TIMOVO_BACKUP_PIPELINE_APPROVED` or run a production export before proof. |
| Auth hardening | Leaked-password protection reported disabled | Review plan support, enable only with explicit approval, then retest signup/password changes and rerun the security advisor. |
| Production release | Not approved | Complete blocking gates, document rollback, and obtain explicit owner approval before production migration/deployment. |

## Preview and production safety

Candidate preview: https://release-launch-candidate.timovo.pages.dev

The preview may share the production Supabase project. Do not use it for real account registration, sign-in, private document/photo uploads or bookings.

Production remains on `main` commit `ce371df2055fbbcda4c03e0a89188e33d5fe97d2`. No production migration, production deployment, live payment activation or production backup export has been authorized or performed.

PR #32 remains a draft targeting `main`. Do not merge or deploy it without explicit owner approval.
