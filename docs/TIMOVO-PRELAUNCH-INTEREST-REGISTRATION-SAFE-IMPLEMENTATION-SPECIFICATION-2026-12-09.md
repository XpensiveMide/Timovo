# TIMOVO Pre-Launch Interest Registration — Safe Implementation Specification

**Status:** Design only; not accepting submissions  
**Branch:** `feature/timovo-live-trip-map`  
**Date:** 2026-12-09

## 1. Purpose

Provide a low-friction way for people to express interest in TIMOVO before live transport services open. This is an expression of interest, not a ride booking, job offer, driver approval, partnership agreement, or promise of service availability.

The form must not imply that TIMOVO currently operates in every Nigerian state. Any future availability notice must be limited to a verified service, city and launch date.

## 2. Registration categories

A visitor chooses exactly one primary category:

- Passenger
- Driver
- Bike / delivery partner
- Business / organisation
- Logistics / fleet partner

The category controls only the optional follow-up questions. A person may later express interest in another category without creating duplicate accounts or profiles.

## 3. Minimum data

Collect only what is needed to send a requested pre-launch update:

| Field | Required? | Rule |
|---|---|---|
| First name or preferred name | Optional | Do not require legal name |
| Email address OR phone number | One required | User chooses their preferred contact channel |
| State | Required | Nigerian state selector |
| City / town | Required | Free text; don't claim service is active there |
| Interest category | Required | One of the categories above |
| Consent to pre-launch updates | Required | Separate, unticked consent |
| Short note | Optional | Warn users not to include sensitive data |

Do **not** collect government ID, BVN, NIN, licence, vehicle registration, bank details, card details, passwords, precise home address, live location, selfies, health data, or document uploads in the pre-launch interest form.

Do not request a CV or charge a registration fee. Interest registration does not guarantee employment, driver approval, passenger service, or a partnership.

## 4. Category-specific optional questions

Ask only if useful and keep them optional:

- Passenger: preferred service (ride, executive, express, parcel).
- Driver / delivery partner: broad vehicle or service type; do not ask for plate number or documents.
- Business: organisation type and broad service need; no confidential company information.
- Logistics / fleet: broad vehicle capacity category; no registration or insurance documents.

Do not ask about earnings expectations or promise fares, commissions, job availability or onboarding dates.

## 5. Consent and privacy notice

Use a separate, unchecked checkbox with plain language:

> I agree that TIMOVO may use the contact detail I provide to send me pre-launch updates about the category and location I selected. I understand this is not a booking, job application or guarantee that a service is available. I can ask TIMOVO to stop contacting me.

The form must link to a published privacy notice before it accepts submissions. The notice must identify the responsible operator and contact route, explain purposes, lawful basis, retention period, access controls, processors, user rights and how to withdraw consent. Do not invent a legal company name, postal address, privacy email or phone number.

No marketing consent should be bundled with unrelated terms. Do not pre-tick the checkbox.

## 6. Safe submission behaviour

Until the receiving backend, privacy notice, access controls, spam protection and deletion workflow are implemented and tested, the page must remain informational and must not pretend to submit or save data.

When enabled in a later approved release:

1. Validate on the server, not only in browser JavaScript.
2. Normalise contact data and validate state/category values.
3. Use rate limiting and abuse controls that do not block legitimate low-bandwidth users.
4. Apply a short, documented retention period for inactive pre-launch leads.
5. Restrict access to named staff with a legitimate follow-up role.
6. Keep access and export audit records.
7. Do not expose submissions in public pages, client-side source, analytics URLs or logs.
8. Provide a tested unsubscribe / withdrawal and deletion process.
9. Never reuse these records as passenger, driver or business accounts without a separate onboarding flow and consent.
10. Never send unsolicited bulk messages or add contacts to WhatsApp groups without permission.

## 7. Zero-cost implementation direction

Use the existing Cloudflare Pages static site and existing Supabase project only after the recovery gate is met. Do not add paid services, paid messaging, paid KYC, new storage, new Cloudflare products or new billing.

Before writing any lead records to the live Supabase project, complete:
- Full database backup and successful isolated restore.
- Auth and Storage recovery evidence.
- Separate minimal table design and RLS review.
- Server-side validation and rate-limit design.
- Privacy notice and named data controller/contact route.
- Synthetic tests for anonymous access, unauthorised reads, duplicate submissions, withdrawal, deletion and abuse.
- Explicit approval for the production change.

The interest table must be isolated from existing user profiles, bookings, driver records, messages and payment tables. Do not add public INSERT/SELECT access to existing business tables as a shortcut.

## 8. Acceptance checklist

- [ ] Form is clearly labelled pre-launch interest, not a live booking or job application.
- [ ] Visitor can choose passenger, driver, delivery, business or logistics interest.
- [ ] Only minimum contact and location information is requested.
- [ ] Consent is specific, separate and unchecked by default.
- [ ] No sensitive identity, financial or vehicle documents are requested.
- [ ] Privacy notice is published and accurate before submissions are enabled.
- [ ] Server-side validation, rate limiting and staff-only access are tested.
- [ ] Unsubscribe, withdrawal, retention and deletion are operational.
- [ ] No existing TIMOVO account, booking or production workflow is modified.
- [ ] User explicitly approves production activation after backup and restore gates pass.

## 9. Current decision

**Do not activate data collection yet.** The TIMOVO database/Auth/Storage backup and restore process remains incomplete, and the privacy controller/contact details and published privacy notice have not been confirmed. The landing page remains a public-information concept until those conditions are met.

No database objects, accounts, user data, payment systems, secrets, storage buckets, production code or deployments are changed by this specification.
