# TIMOVO public pilot launch gates

This checklist defines the release gates for the public TIMOVO website and first operating pilot. It is intentionally stricter than a successful static Pages build.

## Two-stage public launch strategy

TIMOVO should become publicly visible before a driver network exists. The founder has confirmed that real admin and passenger accounts are already in use on a real phone. The absence of recruited drivers is therefore a supply-building task, not a reason to hide the product.

### Stage 1 — Public discovery and driver recruitment

- Make the public landing page explain rides, deliveries, driver-set fares, safety and the TIMOVO driver opportunity.
- Keep the driver recruitment section visible without requiring visitors to discover a collapsed menu.
- Let interested drivers create one account, open the Driver workspace and submit an application.
- Be transparent that applications can be received nationwide, while actual ride dispatch is enabled only in activated service areas.
- Do not promise guaranteed earnings, instant activation, or available rides where no approved driver is online.
- Existing admin and passenger accounts remain intact; do not reset, recreate or migrate their identities.

### Stage 2 — Local operating pilot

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
| Current-main integration | Integrated on current-main snapshot; seven application checks passed on candidate `b89e4591e0b7d227058c3225f65a0fbc4d2256f6` | This candidate is based directly on current main; keep PR checks green. The isolated schema replay passed on the immediately preceding code commit `b89e4591e0b7d227058c3225f65a0fbc4d2256f6`; the current branch head is documentation-only. |
| Passenger/driver dual-workspace | Passed in isolated schema replay on code commit `b89e4591e0b7d227058c3225f65a0fbc4d2256f6`; live end-to-end flow pending | Run isolated end-to-end sign-up and workspace switching with separate test accounts. |
| Driver registration and document submission | Existing schema verified; end-to-end test pending | Test identity, licence, vehicle, private uploads and admin decisions. |
| Admin verification and dispatch eligibility | Existing policies and RPCs; end-to-end test pending | Prove pending/rejected/expired drivers cannot go online or receive/accept trips. |
| Profile and iPhone uploads | Automated checks present; device test pending | Save profile photo and driver documents, reload, confirm persistence. |
| Booking, offers and trip lifecycle | Automated regression coverage present; live workflow test pending | Passenger booking, driver quote, passenger accept/decline, pickup PIN, completion, cancellation. |
| Express/Logistics delivery | Passed in isolated schema replay on code commit `b89e4591e0b7d227058c3225f65a0fbc4d2256f6` | Complete authenticated proof upload/readback on a device and verify participant-only retrieval. |
| Push notifications | Subscription backend and policy tests present; delivery sender not verified | Real device subscription and event delivery test. |
| Payments/refunds | Live payments remain locked | Test-mode payment, webhook signature/idempotency, reconciliation and refund round-trip. |
| Backup and recovery | Blocked / not approved | Backup helper scripts compile and offline integrity tests pass, but complete database + Auth + Storage restore and account/session continuity have not been proven. Do not set TIMOVO_BACKUP_PIPELINE_APPROVED or run a production export. |
| Security review | Read-only review documented; leaked-password protection still disabled | Enable leaked-password protection in Supabase Auth settings if supported by the current plan; re-run advisor; preserve tests for AAL2/admin RPCs and the intentional public trip-share token endpoint. |
| Production release | Not approved yet | All blocking gates pass, rollback plan checked, then explicit production release. |

## Latest candidate evidence (2026-12-18)

- Candidate head: `b89e4591e0b7d227058c3225f65a0fbc4d2256f6`.
- Seven application checks on that exact commit passed: dashboard UX, driver onboarding, passenger/profile regression, inline JavaScript syntax, push-subscription function validation, and backup-helper validation.
- The profile regression includes photo upload, persisted URL, fresh profile read, and cross-user private-folder rejection.
- The full isolated schema replay completed successfully on code commit `b89e4591e0b7d227058c3225f65a0fbc4d2256f6`: schema-only baseline restore, six pending feature migrations, Express/Logistics security and lifecycle, dual-workspace boundaries, driver-location privacy, strict driver-set fare RPC permissions/state invariants, and local Auth/TOTP/private Storage checks all passed. The current branch head `d4a1512eea264eaf83b4ca61b474d4dfdf057119` changes only this checklist documentation; no application code or migrations changed after the successful replay.
- No production migration, production deployment, live backup export, or live payment enablement has been performed.

## Production safety

- Do not apply candidate migrations to production until the same migrations pass against an isolated Supabase database and are reviewed.
- Do not enable live payment collection before full payment and refund verification.
- Do not enable driver availability or dispatch for an unverified driver.
- Do not use the Cloudflare preview to test accounts while it shares the production Supabase project.
- A successful Cloudflare Pages build proves deployment only; it does not prove sign-in, database, storage, payment, notification or trip operations.
- No production database migration or production deployment is authorized by this checklist.
