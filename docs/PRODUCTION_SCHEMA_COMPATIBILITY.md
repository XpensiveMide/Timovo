# TIMOVO production compatibility review

Review date: 2026-12-27
Project: `xgtqeoeuxlvqwyqyolki`
Scope: read-only review of the nine new migrations in PR #135 against the live production schema.

## Confirmed from the live schema
- The project is active and healthy on PostgreSQL 17.
- The columns referenced by the new FairFare readiness, driver payout, vehicle-document, booking, service-city and account-consent migrations are present.
- The existing private service-area compliance snapshot function and active-session helper are present.
- The existing booking validator function and canonical `validate_new_booking_trigger` are present.
- The live `bookings` and `driver_offers` tables already have multiple operational triggers. The new booking-area migration was adjusted to replace the canonical booking validator trigger instead of creating a second trigger that would execute the same validator twice.
- The dispatch-time migration replaces the existing driver-offer service-area trigger and adds a booking-acceptance recheck trigger.
- No production migration was executed during this review.

## Critical operational gate
The live database currently reports:
- 31 active Nigerian service cities.
- 0 active cities with any `service_area_compliance` record.
- 0 total compliance records.

The proposed booking gate requires eight documented local checks for each service/city combination. Consequently, after the proposed booking and dispatch gates are applied, no city currently has the recorded evidence needed to accept new car rides or motorcycle parcel bookings. This is a fail-closed safety outcome, not a database error.

Do not insert placeholder approvals, automatically mark cities approved, or weaken the gate to make the booking button appear active. Before enabling a city, the operator must review and record real evidence for legal authority, local permits, insurance liability, driver verification, vehicle roadworthiness, safety plan, emergency response and customer support for each service mode.

Driver recruitment and application intake can continue separately. Driver approval does not itself authorize dispatch in a city.

## Remaining validation before merge
- Complete the GitHub Actions checks on the latest PR head, including the booking service-area regression and Android build.
- Review the privacy-version transition against the published legal documents and client signup/re-consent UI.
- Verify Paystack OTP finalization and payout guards in the isolated tests. Do not enable live payout processing.
- Reconcile the nine migration versions against the production migration ledger and keep the release migration sequence intact.
- Perform Android real-device acceptance and complete a signed release before Google Play submission.

## Release boundary
PR #135 remains a draft. Do not merge or deploy its migrations until the remaining checks pass and the business explicitly confirms the city/service approval records are ready. Preserve all existing accounts, bookings and production data.
