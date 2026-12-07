# TIMOVO Driver Standards, Work Commitment, and Fitness-for-Duty Policy — 2026-12-07

**Status: proposed product and operations policy. Documentation only. Not deployed or enforced in production.**

## Purpose

TIMOVO is building a dependable transport and delivery service. Drivers who register must understand that approval is a commitment to provide safe, respectful, reliable service—not merely to create an account or occupy a place on the platform.

TIMOVO welcomes applicants who are ready to work, take responsibility for their conduct, communicate professionally, and build a dependable service record.

## Driver commitment shown before registration

> **TIMOVO DRIVER COMMITMENT**
>
> TIMOVO is for drivers who are serious about working and serving passengers responsibly.
>
> By applying, I confirm that:
>
> - I intend to accept and complete trips responsibly when I choose to go online and make myself available.
> - I will keep my profile, contact details, vehicle information, licence, insurance and required documents accurate and up to date.
> - I will only use a vehicle that TIMOVO has verified and approved for my account and the specific trip.
> - I will communicate respectfully, arrive as agreed, follow the accepted fare and trip details, and never abandon a passenger without following the proper cancellation process.
> - I will obey traffic laws, drive safely, and never drive while impaired by alcohol, illegal drugs, or any medication that makes driving unsafe.
> - I will not threaten, harass, discriminate against, deceive, or exploit passengers, other drivers, or TIMOVO staff.
> - I understand that serious misconduct, dishonesty, unsafe driving, repeated unjustified cancellations, or repeated failure to honour accepted trips can lead to review, suspension, or removal from the platform.
> - I understand that going online means I am declaring myself ready, legally permitted, alert, and fit to drive.
>
> I understand that TIMOVO values reliability, ambition, honesty, professionalism, and consistent effort.

Applicants must actively confirm the commitment. Do not pre-tick the acknowledgement.

## What TIMOVO means by a serious and hardworking driver

Assess observable conduct and readiness—not slogans, personality assumptions, wealth, or a person's current employment status.

A driver is expected to:

1. Complete identity, licence, vehicle, and other legally required verification.
2. Keep the approved vehicle safe, roadworthy, clean, and accurately represented.
3. Set availability honestly and accept only work they can reasonably fulfil.
4. Respond to accepted trips, arrive within the stated or communicated time, and keep passengers informed of delays.
5. Complete accepted trips unless a legitimate safety, emergency, or other permitted reason requires cancellation.
6. Treat passengers with respect and protect their privacy.
7. Report accidents, safety incidents, vehicle faults, and account compromise promptly.
8. Follow platform rules, lawful instructions, and fair customer-service standards.

Being unemployed before applying is not a reason for rejection. The relevant question is whether the applicant is ready and eligible to do the driver work they are applying to perform.

## Fitness-for-duty and alcohol/drug safety rule

- A driver must never go online, accept a trip, or transport a passenger while impaired by alcohol, recreational drugs, or medication that makes driving unsafe.
- A driver who has consumed alcohol must not drive for TIMOVO. Do not set an informal drink-count threshold; impairment and legal limits vary, and the safe platform rule is no alcohol before or during driving duty.
- Drivers must not consume alcohol or impairing substances during an active shift or while responsible for a passenger or delivery.
- If a driver feels impaired, unusually drowsy, unwell, or unsafe to drive, they must go offline and must not accept work.
- If a passenger or staff member reports suspected impairment, TIMOVO should stop new dispatch to that driver while a prompt, fair safety review is conducted.
- Where there is an immediate danger, prioritize passenger safety, arrange a safe alternative, and contact emergency services where appropriate.
- Any testing or evidence-gathering must comply with applicable law, privacy requirements, and a fair process. Do not publicly label or shame a driver based on an unverified allegation.
- The policy concerns fitness to drive and conduct while working. It must not be used to discriminate against someone merely because they have sought treatment or are in recovery.

## Fair performance management

Use verified platform events and context, not rumours or arbitrary quotas.

Possible indicators:
- accepted-trip completion rate;
- driver-initiated cancellation rate, with permitted reasons excluded;
- punctuality measured against agreed pickup time and reasonable traffic conditions;
- passenger complaints supported by evidence;
- safety incidents and verified policy breaches;
- document and vehicle compliance;
- responsiveness and communication during accepted trips.

Do not penalize drivers for:
- declining a trip before accepting it;
- poor network coverage or app outages outside their control;
- traffic, weather, road closures, emergencies, or passenger no-shows;
- using an approved cancellation reason;
- reporting a safety concern in good faith.

Do not set minimum daily hours, trip counts, or acceptance quotas until TIMOVO has validated demand, driver supply, service-area conditions, and the economic impact. Drivers should not be pressured to drive when tired or unsafe.

## Progressive review and enforcement

1. **Coaching/reminder:** for minor first-time service issues where there is no safety risk.
2. **Formal warning:** for repeated, verified service failures or dishonesty.
3. **Temporary restriction:** where additional training, document correction, or investigation is required.
4. **Immediate safety suspension:** where there is credible evidence of impaired driving, violence, threats, identity fraud, dangerous driving, or another serious immediate risk.
5. **Removal:** for substantiated serious misconduct or repeated breaches after fair review.

A driver should receive the reason for an adverse decision, an opportunity to respond where safe and lawful, and an appeal route. A safety suspension may remain in place during the investigation.

## Registration and admin workflow requirements

- Show the commitment before the driver application form.
- Require an explicit, unticked acknowledgement and store its policy version and acceptance timestamp.
- Ask applicants to confirm they are legally eligible, have the required licence, and understand the no-impaired-driving rule.
- Keep driver application, identity verification, vehicle approval, and driver activation as separate gates.
- Do not activate a driver until required checks and at least one exact vehicle approval are complete.
- Add a fitness-for-duty declaration when a driver goes online: “I am alert, sober, legally permitted, and fit to drive.”
- Provide a one-tap go-offline action and a safe way to report illness, fatigue, impairment, vehicle defects, or emergencies.
- Give admins structured incident categories, evidence notes, decision reasons, review timestamps, and appeal status.
- Restrict access to sensitive allegations and identity/medical information. Do not collect unnecessary health details.
- Keep a tamper-evident audit trail for policy acceptance, driver status changes, suspensions, appeals, and reinstatements.

## Suggested driver registration acknowledgement

Checkbox text:

**“I have read and agree to the TIMOVO Driver Commitment and Fitness-for-Duty Policy. I am applying because I am ready to work responsibly, and I will never drive for TIMOVO while impaired by alcohol, drugs, or anything else that makes driving unsafe.”**

The applicant must be able to open and read the full policy before checking the box.

## Rollout and launch safeguards

- This policy is a proposed standard, not a claim that current production registration already enforces it.
- Before implementation, inspect the current driver registration, driver approval, vehicle approval, online/offline, and admin suspension flows.
- Implement the policy acknowledgement with a versioned database record and server-side enforcement; a browser-only checkbox is not sufficient.
- Define the lawful verification and incident-response process for each operating city before activating drivers there.
- Test accessibility, mobile usability, false reports, appeals, emergency offline behaviour, and audit logging.
- Do not introduce paid identity checks, drug tests, or third-party screening without user approval, a lawful basis, clear costs, and a funded operating plan.
- Do not launch a city until there are enough approved, fit, active drivers and a functioning support and safety response process.

**No production code, database schema, driver account, or deployment was changed by creating this policy document.**
