# TIMOVO INCIDENT RESPONSE AND CUSTOMER SUPPORT OPERATIONS PLAYBOOK
**Date:** 9 December 2026  
**Status:** Proposed operating standard — not yet staffed, legally approved, or activated  
**Product:** TIMOVO — Every Move, Elevated.

## 1. Purpose and operating principles

This playbook defines how TIMOVO should receive, triage, investigate, resolve, and learn from passenger, driver, parcel, payment, vehicle, and platform incidents.

The operating principles are:
- Protect life and immediate safety before fares, property, ratings, or platform reputation.
- Be honest about what TIMOVO can and cannot do. Never imply that submitting an in-app report automatically contacts police, an ambulance, or a roadside responder.
- Give every accepted case a reference, accountable owner, status, next step, and recorded outcome.
- Preserve relevant evidence lawfully and restrict access to people who need it.
- Treat passengers and drivers fairly; do not assume guilt from an allegation or rating.
- Keep a clear distinction between an emergency, a safety incident, a service complaint, and a payment dispute.
- Do not open a city or service until there is a real response arrangement for the risks it creates.

## 2. Support scope and channels

The future support operation should cover:
1. Account access, identity checks, and verification.
2. Booking, driver offers, cancellations, no-shows, and fare disagreements.
3. Driver and passenger conduct, harassment, discrimination, threats, and misconduct.
4. Accidents, injuries, vehicle breakdowns, unsafe vehicles, and roadside issues.
5. Lost property and parcel delay, damage, loss, or failed delivery.
6. Payment status, duplicate charges, refunds, and payout enquiries.
7. App errors, location problems, privacy requests, and suspected account compromise.

Before launch, publish only channels that are actually monitored. Each channel must show its operating hours, expected response window, emergency limitations, and an alternative route for urgent danger. Do not publish a fictional phone number, email address, office, or 24-hour promise.

## 3. Severity and triage

### Critical — immediate danger or serious harm
Examples: serious crash, injury, credible threat, assault, missing person concern during an active trip, suspected abduction, or immediate danger to a child or vulnerable person.

Required response:
- Tell the person to contact the appropriate local emergency service immediately where safe and possible.
- The existing app emergency control currently opens the phone dialler for 112; it does not itself contact TIMOVO dispatch or send responders.
- If a trained and staffed TIMOVO safety function exists at the time, it should acknowledge, preserve the case, support the caller without delaying emergency services, and escalate under its approved protocol.
- Restrict access to the case and preserve relevant trip, communication, and location evidence under the approved retention rules.
- Do not promise rescue, police attendance, ambulance arrival, or a particular outcome.

### High — significant safety, security, or financial exposure
Examples: alleged harassment without immediate danger, unsafe vehicle, suspected fraud, account takeover, missing high-value parcel, or confirmed duplicate charge.

Required response:
- Prioritise human review.
- Consider proportionate temporary protective measures, such as preventing a disputed vehicle from receiving new bookings while it is assessed.
- Notify affected parties only where lawful and safe; avoid revealing a reporter's identity unnecessarily.
- Record the reason, reviewer, evidence, decision, and appeal route.

### Standard — service or account issue
Examples: routine cancellation disagreement, fare clarification, delayed non-urgent parcel, app usability issue, or general account question.

Required response:
- Acknowledge through a monitored channel.
- Collect only the details needed to investigate.
- Explain the next step and expected response window.
- Close only after recording the outcome and notifying the user.

## 4. Standard case lifecycle

Every support case should follow this lifecycle:

1. **Received:** create a unique case reference and timestamp.
2. **Safety check:** ask whether anyone is in immediate danger or needs urgent medical help. Do not make the user complete a long form before giving emergency guidance.
3. **Classified:** assign category, severity, city, service, and whether a trip or parcel is active.
4. **Assigned:** give the case to a named trained owner or queue with an accountable supervisor.
5. **Acknowledged:** tell the reporter that the case was received, what happens next, and how to provide further information.
6. **Evidence preserved:** capture relevant records using controlled access and lawful retention.
7. **Investigated:** review relevant booking, offer, payment, vehicle, communication, and location records only to the extent necessary.
8. **Decision:** document findings, reasons, actions, and any unresolved uncertainty.
9. **Communicated:** explain the outcome in clear language, subject to privacy and safety restrictions.
10. **Appeal or review:** provide a route for a person to challenge a material decision.
11. **Closed:** record closure reason, owner, timestamps, and any follow-up.
12. **Learning:** identify product, training, policy, or operational changes without exposing personal information.

A case must not be marked resolved merely because an automated message was sent.

## 5. Accident, injury, and immediate safety procedure

For a reported crash or injury:
- Put emergency medical care and personal safety first.
- Encourage the caller to move away from immediate danger only if it is safe to do so.
- Direct the person to the relevant local emergency service; do not delay this for TIMOVO verification.
- Do not ask an injured person to take photographs, argue about fault, or continue a trip.
- If TIMOVO staff are actually on duty, record the case reference, time, booking reference, safe callback method, and known location. Avoid repeated calls that could increase danger.
- Preserve the trip and vehicle assignment snapshots, relevant messages, reports, and location records according to approved access and retention rules.
- Do not decide legal fault or promise insurance coverage. Refer claims to the relevant insurer or authorised claims handler once verified.
- Suspend a vehicle or account only where proportionate and supported by policy; record the reason and review route.

## 6. Vehicle breakdown and roadside assistance

A breakdown is not automatically an emergency, but it can become one if the vehicle is stopped in a dangerous place or someone is injured.

Future workflow:
1. Ask whether the vehicle is in a safe location and whether anyone is injured or threatened.
2. If there is immediate danger, direct the user to emergency services.
3. Record the booking, vehicle, driver, passenger, location shared voluntarily, and a safe contact method.
4. Help the parties agree on a safe next step without forcing them to continue in an unsafe vehicle.
5. Arrange a replacement ride or roadside provider only if that service is genuinely available and confirmed.
6. Record any extra fare, refund, or expense decision transparently.
7. Require inspection and re-approval before a vehicle with a safety-related defect returns to service.

Do not advertise a roadside network until provider agreements, geographic coverage, operating hours, pricing, insurance, and response capability have been checked.

## 7. Harassment, threats, discrimination, and conduct complaints

- Receive reports respectfully and without blaming the reporter.
- Ask what happened, when, where, whether the trip is active, and what immediate protection is needed.
- Do not require a confrontation or direct mediation between the parties.
- Restrict case access; never disclose private contact details or the reporter's identity without a lawful and necessary reason.
- Preserve relevant trip, chat, offer, vehicle, and report records.
- Give the reported person a fair opportunity to respond when safe and appropriate, without exposing the reporter to retaliation.
- Use proportionate actions based on evidence and risk, including warnings, temporary restrictions, retraining, or removal after due review.
- Provide an appeal or independent review route for significant sanctions.
- Escalate credible threats or suspected criminal conduct to the appropriate authorities where required and lawful.

## 8. Payment, refund, and cancellation disputes

Support staff must not mark a payment as successful based only on a screenshot, browser redirect, or passenger statement. Use the verified payment-provider and server-side transaction record.

For every payment case, check:
- Booking reference and booking status.
- Payment attempt reference and provider reference.
- Currency and exact amount.
- Authoritative provider verification and webhook outcome.
- Whether another successful payment exists for the same booking.
- Whether the booking was cancelled, completed, or otherwise changed.
- Whether a refund has actually been initiated and confirmed.

Do not promise a refund until an authorised refund process exists and the provider confirms its status. Record the amount, reason, authoriser, provider reference, and final result. Escalate duplicate charges, payment/booking race conditions, and successful payment after cancellation to the finance and engineering owners.

## 9. Parcel and logistics incidents

For a delayed, missing, damaged, tampered, or incorrectly delivered parcel:
- Confirm sender, recipient, booking reference, parcel status, and the last verified handover event.
- Review collection and delivery evidence with restricted access.
- Do not disclose recipient or sender contact information beyond what is needed to complete the delivery.
- For a suspected prohibited or dangerous item, stop handling and follow applicable law and approved safety procedures; do not ask staff or drivers to inspect a dangerous substance.
- Record custody changes, failed delivery attempts, return instructions, and any agreed charges.
- Escalate suspected theft, fraud, threats, or injury through the relevant safety pathway.
- Do not promise compensation until the applicable contract, cover, evidence, and claims process have been verified.

## 10. Privacy, evidence, and records

- Collect the minimum information necessary for the case.
- Use role-based access and log access to sensitive incident evidence.
- Do not place identity documents, private phone numbers, precise trip locations, or sensitive allegations in public notes or marketing tools.
- Do not download or forward evidence to personal devices or informal chat groups.
- Preserve evidence against unauthorised alteration; record who accessed or changed a case and when.
- Apply a documented retention schedule, legal holds, and secure deletion process after Nigerian legal review.
- Explain privacy rights and the official contact route in the published privacy notice.
- Do not promise absolute confidentiality where disclosure is legally required or necessary to address an immediate threat; explain limits clearly.

## 11. Staff roles and accountability

Before any public launch, appoint and train:
- **Support agent:** receives and records cases; cannot independently approve high-risk sanctions or refunds.
- **Safety case lead:** owns critical/high safety cases and escalations.
- **City operations lead:** confirms local driver/vehicle/service availability and coordinates operational incidents.
- **Finance owner:** reconciles payments and authorises refunds under documented limits.
- **Trust and review lead:** conducts fair conduct investigations and appeals.
- **Privacy/security owner:** handles privacy incidents, access control, and data-breach escalation.
- **Engineering on-call owner:** investigates platform failures and preserves technical evidence.
- **Accountable manager:** ensures staffing, oversight, training, and incident learning.

One person may hold multiple roles during a small pilot only if conflicts of interest are controlled and a second reviewer is available for serious decisions.

## 12. Response targets — proposed, not a current promise

The following are internal planning targets only. They must not be advertised as customer guarantees until staffing, workload tests, monitoring, and escalation cover demonstrate that they can be met.

| Severity | Proposed acknowledgement target | Proposed ownership |
|---|---:|---|
| Critical | Immediate triage while staffed; emergency services first | Safety lead/on-call manager |
| High | Within 1 staffed hour | Safety or specialist case owner |
| Standard | Within 1 business day | Support queue |
| Appeal | Acknowledge within 2 business days | Reviewer not responsible for original decision where practicable |

If no team is staffed, the interface must say so honestly and must not imply that a case is being actively monitored.

## 13. Platform and notification reliability

- A case record must be committed independently of optional notification delivery wherever technically possible.
- Use a durable outbox/retry pattern so a notification failure does not silently erase a report.
- Show a persistent case reference and status in the user's account.
- Provide safe fallback contact instructions when realtime or push notifications fail.
- Log delivery attempts and expose operational failures to authorised staff.
- Never treat a push notification as proof that a human has seen or acted on an emergency.
- Test duplicate submissions, network loss, retries, delayed webhooks, and concurrent updates.

## 14. Training, drills, and quality assurance

Before launch:
- Train all support and operations personnel on emergency limitations, privacy, impartiality, evidence handling, de-escalation, and escalation.
- Run tabletop exercises for a serious crash, harassment allegation, unsafe vehicle, lost parcel, duplicate payment, account takeover, and system outage.
- Test the actual published phone/email/in-app routes from a passenger and driver account.
- Verify that a report remains recorded when notification delivery fails.
- Audit a sample of closed cases for timeliness, respectful communication, evidence access, fairness, and correct outcome.
- Re-train after policy changes and serious incidents.

## 15. Public communication templates

### Report received
“We’ve received your report [case reference]. We’ll review the information and update you through [verified channel]. If anyone is in immediate danger or needs urgent medical help, contact the appropriate emergency service now. Submitting this report does not itself dispatch emergency responders.”

### Payment under review
“We’re checking the payment against the booking and payment-provider records. Your reference is [reference]. We’ll update you when the payment status is verified. Please do not share your password, one-time code, or full payment-card details.”

### Service interruption
“TIMOVO is experiencing a service interruption in [confirmed area/service]. New bookings may be delayed or unavailable. We’ll update this notice when service is verified as restored. Please do not rely on an unconfirmed booking.”

### Case outcome
“Your case [reference] has been reviewed. The outcome is [clear summary]. We took the following action: [action, where disclosure is appropriate]. If you believe important information was missed, you can request a review through [verified appeal channel].”

## 16. Launch gates — must all be met

Do not launch a city/service until:
- A real support channel is published and tested.
- Named, trained case owners and escalation cover exist for the advertised operating hours.
- Emergency wording accurately explains what TIMOVO does and does not do.
- A case-management workflow records references, owners, status, evidence access, decisions, and appeals.
- Safety reports can be stored even if notification delivery fails.
- Payment reconciliation and refund authority are documented and tested.
- Vehicle suspension, reinspection, and reinstatement procedures exist.
- Parcel custody and claims procedures exist for any parcel service being offered.
- Privacy notice, retention schedule, and incident-breach procedure are approved.
- Local city operations and actual driver/vehicle supply are verified.
- Tabletop exercises and end-to-end tests pass.
- A manager signs off the city/service launch checklist.

## 17. Current status and known limitations

This document is a proposed operating playbook, not evidence that TIMOVO currently has a staffed support centre, emergency dispatch, 24/7 monitoring, roadside network, insurer, refund desk, or incident-response team.

The current app's emergency control opens the phone dialler for 112; it does not dispatch TIMOVO responders. Existing report and admin-review features do not establish that a human team is staffed or monitoring continuously. Payment cancellation/refund and notification reliability gaps identified in the technical reviews must be resolved before related promises are made.

The current pilot readiness review found no approved, available driver with a verified operating city among the reviewed driver records. Configured active city entries do not by themselves prove service availability. Public launch claims must reflect verified live capacity, city by city.

## 18. Required approvals

Before adoption, obtain review from:
- Nigerian transport and consumer-protection counsel.
- Data-protection/privacy adviser.
- Payment/finance owner and payment provider as applicable.
- Insurance/claims adviser for any insured service.
- City operations and safety leads.
- Product/security engineering owner.
- Founder/accountable manager.

Record the approved version, effective date, owner, review date, and change history.
