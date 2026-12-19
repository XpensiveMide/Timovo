# TIMOVO Express & Logistics — Mobile QA Plan

**Status:** Pre-release checklist for PR #34. This document does not certify that the feature is deployed or manually tested.

## Safety boundary

- Run functional tests only against an isolated staging Supabase project or the disposable local Supabase stack.
- Never enter production customer credentials, upload real identity documents, or create test deliveries against the live TIMOVO database.
- Do not use the Cloudflare preview for authenticated testing while it points to the live Supabase project.
- Use synthetic names, phone numbers, addresses, parcels, and images.
- Keep PR #34 unmerged until the owner reviews the results and explicitly approves release.

## iPhone layout checks

Test Safari on an iPhone in portrait orientation, then repeat in landscape if practical.

- [ ] Booking form fits the screen without horizontal scrolling.
- [ ] Express and Logistics service selection reveals the recipient and parcel fields.
- [ ] Labels, validation messages, and required-field indicators remain readable.
- [ ] On-screen keyboard does not hide the active field or the submit/continue action.
- [ ] Buttons and upload controls are easy to tap and do not overlap.
- [ ] Booking confirmation shows the parcel summary and masks the recipient phone number.
- [ ] Passenger delivery timeline is readable at narrow screen widths.
- [ ] Long package descriptions and delivery notes wrap without breaking the layout.
- [ ] Proof image fits the screen and does not expose a public storage URL.
- [ ] Driver milestone controls remain visible and distinguishable on a small screen.

## Account profile persistence regression

This is a required check because a profile photo or name can appear saved locally but disappear after a refresh.

Use an existing synthetic test account in isolated staging; do not create or edit a real customer account.

- [ ] Change the profile display name and save; sign out and back in, then confirm the saved name remains.
- [ ] Upload a profile photo; wait for the save confirmation, refresh Safari, and confirm the same photo remains.
- [ ] Open Account Settings again and confirm the saved name, phone number, and avatar match the persisted profile record.
- [ ] Repeat after closing and reopening the Safari tab.
- [ ] If upload succeeds but profile persistence fails, show an explicit failure and do not claim the profile photo is saved.
- [ ] Confirm one account cannot change or read another account's profile or avatar.

## Passenger booking checks

Use a synthetic passenger and synthetic booking in isolated staging.

- [ ] A normal ride booking still works without delivery-only fields.
- [ ] Express booking rejects missing recipient name, invalid Nigerian phone, missing category, and missing description.
- [ ] Logistics booking applies the same required-field validation.
- [ ] Valid recipient and parcel details are saved and appear after a fresh page load.
- [ ] Confirmation masks the recipient phone number.
- [ ] Passenger sees only bookings belonging to that passenger.
- [ ] Passenger sees the ordered handover timeline for their own delivery.
- [ ] Passenger cannot access proof before a delivered event exists.
- [ ] Passenger can access the temporary proof link after a valid delivered event.

## Driver handover checks

Use a synthetic driver assigned to the synthetic delivery.

- [ ] Driver sees recipient and parcel details for the assigned delivery.
- [ ] Driver can confirm pickup.
- [ ] Driver can mark the parcel in transit after pickup.
- [ ] Driver can record an attempted or unsuccessful delivery with the required note.
- [ ] After an attempted delivery, driver can resume the route and record a later handover.
- [ ] Driver must confirm handover before marking delivered.
- [ ] Driver must provide an allowed image file as proof before marking delivered.
- [ ] Driver cannot skip or replay invalid status transitions.
- [ ] Driver cannot update a delivery assigned to another driver.
- [ ] Driver cannot upload proof for a booking that is not active/assigned.

## Privacy and failure checks

- [ ] An unrelated signed-in test account cannot read the delivery timeline.
- [ ] An unrelated account cannot obtain a signed proof URL.
- [ ] Proof remains inaccessible to the passenger until delivery is completed.
- [ ] Public bucket access is disabled.
- [ ] Invalid MIME types and files over the configured size limit are rejected.
- [ ] Refreshing either workspace does not lose persisted booking details or tracking events.
- [ ] A network failure displays a recoverable message and does not falsely show a successful status update.
- [ ] A failed event write does not display the milestone as completed.

## Administrator failed-delivery queue checks

Use only the disposable local Supabase stack or an isolated staging project with synthetic records and an administrator test account.

- [ ] The queue is visible only after the existing administrator MFA verification succeeds.
- [ ] An expired or locked administrator session clears the queue and does not leave stale delivery data visible.
- [ ] Refresh and query failures clear prior results and show an explicit refresh failure.
- [ ] The queue includes only unsuccessful Express and Logistics bookings from the latest 100 bookings.
- [ ] The displayed date is labelled **Booking created**; do not interpret it as the time the delivery failed.
- [ ] The queue shows only the booking reference, route, city/state, driver-assignment indicator, and booking creation date.
- [ ] Recipient contact details, delivery notes, proof URLs, and storage object paths are not displayed.
- [ ] The queue has no retry, reassignment, close, booking mutation, form, button, or navigation action.
- [ ] Administrators cannot bypass participant-only delivery-event access by querying event history directly.

The failed-delivery queue is intentionally read-only. Support recovery actions and administrator access to delivery-event history are not implemented by this release.

## Release evidence to record

For each test, record: device/browser, test environment, scenario, pass/fail, and a short note. Do not include real customer personal data or authentication secrets.

Release remains blocked until isolated staging or device testing is complete and reviewed.