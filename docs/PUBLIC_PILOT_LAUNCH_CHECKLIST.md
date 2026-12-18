# TIMOVO public pilot launch gates

This checklist defines the release gates for the public TIMOVO website and first operating pilot. It is intentionally stricter than a successful static Pages build.

## Product scope for first public release

- Passenger account creation, sign-in, profile persistence, booking, offer review, cancellation and trip history.
- Driver account creation, driver application, vehicle details, identity/licence/vehicle document uploads, application status and admin review.
- Admin MFA-protected review of driver and vehicle documents, approval/rejection, safety cases and service-area controls.
- Dispatch rules: only approved, document-current, vehicle-verified and available drivers may quote or accept work.
- Driver-set final fare; passenger explicitly accepts or declines.
- Safety: trip PIN, active-trip sharing, trusted contacts, reporting and support.
- Mobile browser compatibility, including iPhone photo/document picker and profile persistence.
- Express/Logistics parcel booking and proof-of-delivery are included in this candidate but require the delivery migration to be tested before being enabled.

## Required release gates

| Gate | Status | Evidence required |
|---|---|---|
| Current-main integration | Integrated on current-main snapshot; candidate CI checks passed | This candidate is based directly on current main; PR checks must pass. |
| Passenger/driver dual-workspace | Isolated schema and permission checks passed; live end-to-end flow pending | Isolated end-to-end sign-up and workspace switching. |
| Driver registration and document submission | Existing schema verified; end-to-end test pending | Test identity, licence, vehicle, private uploads and admin decisions. |
| Admin verification and dispatch eligibility | Existing policies and RPCs; end-to-end test pending | Prove pending/rejected/expired drivers cannot go online or receive/accept trips. |
| Profile and iPhone uploads | Automated checks present; device test pending | Save profile photo and driver documents, reload, confirm persistence. |
| Booking, offers and trip lifecycle | Automated regression coverage present; live workflow test pending | Passenger booking, driver quote, passenger accept/decline, pickup PIN, completion, cancellation. |
| Express/Logistics delivery | Isolated schema replay passed, including delivery security and lifecycle assertions | Complete a real authenticated proof upload/readback on a device and verify participant-only retrieval. |
| Push notifications | Subscription backend and policy tests present; delivery sender not verified | Real device subscription and event delivery test. |
| Payments/refunds | Live payments remain locked | Test-mode payment, webhook signature/idempotency, reconciliation and refund round-trip. |
| Backup and recovery | Blocked / not approved | Backup helper scripts compile and offline integrity tests pass, but complete database + Auth + Storage restore and account/session continuity have not been proven. Do not set TIMOVO_BACKUP_PIPELINE_APPROVED or run a production export. |
| Security review | Read-only review documented; leaked-password protection still disabled | Enable leaked-password protection in Supabase Auth settings if supported by the current plan; re-run advisor; preserve tests for AAL2/admin RPCs and the intentional public trip-share token endpoint. |
| Production release | Not approved yet | All blocking gates pass, rollback plan checked, then explicit production release. |

## Production safety

- Do not apply candidate migrations to production until the same migrations pass against an isolated Supabase database and are reviewed.
- Do not enable live payment collection before full payment and refund verification.
- Do not enable driver availability or dispatch for an unverified driver.
- Do not use the Cloudflare preview to test accounts while it shares the production Supabase project.
- A successful Cloudflare Pages build proves deployment only; it does not prove sign-in, database, storage, payment, notification or trip operations.
- No production database migration or production deployment is authorized by this checklist.
