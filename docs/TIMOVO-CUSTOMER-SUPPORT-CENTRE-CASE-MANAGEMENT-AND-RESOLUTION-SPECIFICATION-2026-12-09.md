# TIMOVO Customer Support Centre, Case Management and Resolution Specification

Date: 2026-12-09  
Branch: `feature/timovo-live-trip-map`  
Status: Product and operations specification — proposed, not implemented  
Scope: Passenger and driver support, complaints, trip safety reports, lost property, payment disputes, refunds, case tracking, staff operations, privacy and launch gates.

## 1. Purpose and non-negotiable principles

TIMOVO needs one understandable place where passengers and drivers can ask for help, report problems, follow progress and receive a fair outcome. Support must work for both sides of a trip and for people who need help before or after a booking.

The support centre must follow these rules:

1. **Safety first:** immediate danger is not an ordinary support ticket. Give clear instructions to contact the appropriate emergency service directly.
2. **Honest availability:** publish only support channels and hours that TIMOVO has actually staffed and tested. Never imply 24/7 monitoring without a real rota and response capability.
3. **A case is not a notification:** every accepted case must have a durable reference and a retrievable status. An in-app notification does not prove a human has read or acted on it.
4. **Fairness to both parties:** complaints are assessed using relevant evidence, both sides can provide information where safe and appropriate, and decisions can be reviewed.
5. **No premature promises:** a refund is not complete until the payment provider confirms it; a lost item is not recovered until the recipient confirms return; a safety report is not resolved merely because its status changed.
6. **Privacy by default:** disclose only the information needed by the assigned case team. Do not expose private phone numbers, identity documents, live location or internal investigation notes unnecessarily.
7. **Human accountability:** AI may help classify or summarise a case, but a responsible human owns consequential decisions.
8. **Preserve existing service:** additions must be backward-compatible and must not casually delete or rewrite existing accounts, bookings, messages, reviews, verification records or safety evidence.

## 2. Support-centre entry points

Provide a clear Help and Support entry in both passenger and driver experiences, with access from:
- The main account/dashboard area.
- Booking details and trip history.
- Payment and transaction history.
- Driver onboarding and verification pages.
- The post-trip completion screen.
- The sign-in/recovery screen where technically appropriate.

The centre should show:
- **Get help** — create a new case.
- **My cases** — view cases the signed-in user is authorised to see.
- **Help articles** — self-service explanations and safety guidance.
- **Emergency help** — a separate, prominent route with honest local instructions.
- **Contact options** — only channels currently staffed and verified by TIMOVO.

Do not publish an invented phone number, email address, office address, WhatsApp line or response promise. Until a channel is operational, show a truthful in-app notice that support-channel availability is limited rather than displaying a dead contact route.

## 3. Case categories and routing

The initial category catalogue should include the following. Categories can be refined after observing real pilot demand.

| Category | Examples | Default handling |
|---|---|---|
| Booking and trip | Booking not appearing, driver did not arrive, trip status incorrect | General support |
| Driver or passenger conduct | Harassment, threats, discrimination, unsafe behaviour, fare disagreement | Restricted conduct investigation |
| Immediate danger | Active threat, crash with injury, urgent medical danger | Emergency instructions first; incident escalation only if staffed |
| Non-emergency safety concern | Unsafe driving reported after a trip, vehicle concern, identity mismatch | Restricted safety case |
| Payment | Charge status, duplicate charge concern, failed checkout, receipt | Payment support |
| Refund or cancellation | Cancellation after payment, refund request, disputed cancellation fee | Financial case with provider verification |
| Lost property | Item left in vehicle, item handed to driver/passenger | Privacy-protected recovery workflow |
| Account and access | Sign-in, password reset, phone/email change, account access | Account support with identity checks |
| Driver onboarding | Application, documents, vehicle review, training | Driver operations |
| App or technical issue | App crash, map/location issue, booking error | Technical support |
| Logistics and business | Parcel, freight, corporate booking, delivery concern | Service-specific operations |

A case may have a primary category and a controlled secondary tag. Users should not be forced to disclose sensitive details in a public or broadly visible text field. Explain that an urgent emergency must not wait for an in-app ticket.

## 4. Emergency versus routine support

The current app's emergency action opens the phone dialler for 112. It does not itself contact emergency services, transmit an SOS to responders, dispatch assistance or guarantee that a TIMOVO employee receives an alert.

The current truthful limitation must remain visible until a real monitored response service exists. The product must not label the existing phone link as SOS dispatch, emergency monitoring or 24/7 safety response.

For immediate danger, the screen should:
- Clearly instruct the user to contact the appropriate local emergency service directly.
- Keep the emergency action separate from the routine support form.
- Avoid suggesting that submitting a case will summon help.
- Offer concise safety guidance that has been reviewed for the relevant operating location.
- Avoid making a user type a long explanation before seeing emergency instructions.

A future TIMOVO incident-escalation feature may be introduced only after named duty owners, backups, staffed hours, reliable alert delivery, acknowledgement, escalation, fallback procedures and drills are in place. A technical alert queue without a person monitoring it is not an emergency response service.

## 5. Case identity, status and customer tracking

Every successfully created case should receive a unique, non-guessable reference. The user must be able to return to the case from the signed-in app without relying on a one-time notification.

Recommended lifecycle:

1. **Submitted** — the case record has been durably saved.
2. **Received** — the system confirms receipt; this is not a human response.
3. **Under review** — a human case owner has accepted responsibility.
4. **Waiting for user** — the team needs information from the reporter.
5. **Waiting for another party/provider** — the case is awaiting a response from an authorised participant or external provider.
6. **Action in progress** — a defined action is being carried out.
7. **Resolved** — the case owner has recorded an outcome and reason.
8. **Closed** — the resolution has been communicated and the case is administratively complete.
9. **Reopened** — permitted when material new information is provided or the stated resolution was not completed.

The interface should distinguish system receipt from human acknowledgement. It should show:
- Case reference and category.
- Related booking or transaction, where applicable.
- Submitted and last-updated dates.
- Current status in plain language.
- A safe summary visible to the customer.
- What the customer can do next.
- Whether TIMOVO is waiting for the customer, another party or an external provider.
- A controlled way to add further information.
- A resolution summary and appeal/reopen route where applicable.

Never display internal staff notes, another person's private details, identity documents, confidential evidence or investigation strategy in the customer-facing case view.

## 6. Case ownership, service targets and escalation

Each active case must have an accountable owner or queue. High-risk safety cases require a designated restricted-access owner and escalation path. Unassigned cases must be visible as unassigned to authorised supervisors.

Recommended operational fields:
- Assigned team and individual owner.
- Priority/severity and reason.
- Human acknowledgement timestamp.
- First meaningful response timestamp.
- Next-action due time.
- Waiting reason and waiting-since timestamp.
- Resolution timestamp and outcome code.
- Escalation level, destination and timestamp.
- Reopen count and appeal status.

Do not publish response-time SLAs until staffing, opening hours, backup coverage and workload capacity have been agreed and tested. Internal target times may be trialled during a controlled pilot, but must be labelled as internal targets rather than customer promises.

Escalate immediately to the designated safety lead when a case describes credible threats, violence, injury, sexual harassment, child-safety concerns, stalking, identity fraud or a serious vehicle-safety issue. Define a separate finance escalation for suspected duplicate charges, unauthorised transactions and paid cancellations without a confirmed refund outcome.

## 7. Complaints, conduct investigations and appeals

Conduct cases must be handled separately from ordinary service questions and restricted to staff with a legitimate need to know.

Minimum process:
1. Record the report, related booking and reporter's description.
2. Preserve relevant evidence and timestamps without altering the original submission.
3. Assess urgency and any immediate service restriction needed to reduce risk.
4. Assign a trained reviewer who is not conflicted.
5. Invite the other participant to respond when safe, lawful and appropriate; do not reveal the reporter's identity or sensitive evidence unnecessarily.
6. Review available booking, offer, vehicle, location, communication and payment records only where authorised and relevant.
7. Record findings, evidence considered, uncertainty and the reason for the decision.
8. Apply proportionate action under a published policy.
9. Notify affected users with an appropriate explanation, without disclosing confidential information.
10. Provide an appeal or second-review path for consequential decisions.

Possible outcomes include no policy breach established, guidance or warning, training requirement, temporary restriction, document/vehicle re-check, suspension or account termination. These are possible policy outcomes, not automatic penalties. Serious safety risks may justify a temporary protective restriction while a review is pending, with a documented reason and prompt reassessment.

Prohibit retaliation against reporters, witnesses or users who appeal in good faith. Do not treat a complaint as proof of guilt. Preserve the ability to correct false or incomplete records through an auditable amendment, not silent deletion.

## 8. Lost-property workflow

Lost-property reporting should be linked to a completed or recently active booking wherever possible.

Suggested journey:
1. Passenger or driver selects the trip and reports the item, approximate location in the vehicle and safe contact preference.
2. TIMOVO creates a restricted lost-property case and notifies the other trip participant through an approved relay.
3. The app avoids exposing either party's personal phone number by default.
4. The parties can coordinate a safe return through the relay or a staffed support owner.
5. The case records agreed handover method, date and confirmation by the receiving party.
6. The case closes only after the return is confirmed or a documented alternative outcome is recorded.

Do not guarantee recovery. TIMOVO must not encourage either party to enter a private home, meet in an unsafe location or share sensitive personal information. Recommend a public, safe handover point where appropriate. For cash, identity documents, medication, weapons or other sensitive/high-risk property, use a reviewed escalation procedure; where a suspected crime or immediate risk exists, advise the user to contact the appropriate authorities. Do not ask users to upload unnecessary identity or financial information as proof of ownership.

The system should support statuses such as reported, other party contacted, response received, return arranged, returned/confirmed, unable to recover and referred for further assistance. Any phone relay or messaging feature must have abuse controls and clear limits.

## 9. Payments, cancellations and refunds

Payment support must distinguish:
- Checkout not started.
- Checkout initiated.
- Provider pending.
- Payment verified successful.
- Payment failed or expired.
- Refund requested.
- Refund processing with provider.
- Partially refunded.
- Refund verified complete.
- Refund failed or requires manual investigation.

A user screenshot or browser redirect is not proof of payment or refund. TIMOVO must use server-side provider verification and reconcile the authoritative transaction reference, amount and currency.

The existing read-only payment review identified critical gaps: concurrent checkout attempts may create multiple payment attempts for one booking; checkout does not reliably prevent another charge after a prior successful attempt; cancellation can occur after successful payment without a refund workflow; stale pending attempts can be marked failed before a late provider success is reconciled; webhook updates may not confirm that the intended row transitioned; and there is no complete refund request/provider-event ledger.

**Release gate:** Do not enable real-money public trips until these issues are resolved, tested under retries and concurrency, and independently reconciled against provider outcomes. A refund request must not be described as money returned. Keep cancellation and refund states separately visible so a cancelled booking with money still owed cannot disappear from the support queue.

Refund decision rules, fees, responsibility allocation and time estimates require legal, financial and provider review. Do not invent a universal refund entitlement or promise a provider processing time without verified terms.

## 10. Evidence, attachments and secure communications

The current safety-report intake is text-based; a secure customer evidence attachment and case conversation workflow was not demonstrated in the reviewed app.

A future attachment service must:
- Use private storage, not public profile-photo storage.
- Authorise upload, read, download and deletion server-side.
- Bind each object to a case and uploader identity.
- Enforce allowed MIME types, file size, file count and safe file-name handling on the server.
- Reject executable or unsupported content.
- Use short-lived signed access where appropriate.
- Record access and evidence actions in an audit history.
- Restrict sensitive safety evidence to specifically authorised staff.
- Define retention and deletion rules before collecting evidence.
- Avoid sending sensitive documents in ordinary notification messages.

Case messages should be append-only from the customer's perspective. Corrections should be additional entries, not silent overwrites. Rate-limit submissions and uploads, protect against spam/harassment, and provide a safe route for users who cannot access their account.

## 11. Staff roles, permissions and audit history

Use separate least-privilege roles, for example:
- General support agent — ordinary account, booking and app cases.
- Payment specialist — payment/refund records needed for financial cases.
- Safety reviewer — restricted safety and conduct cases.
- Safety lead — high-severity incident oversight and escalation.
- Driver operations — onboarding, training and vehicle matters.
- Supervisor — queue allocation, quality review and appeals.
- System administrator — technical configuration, not automatic access to every case's contents.

A person's job title alone must not grant unrestricted access. Use server-side authorisation for every read and write, not just hidden UI controls. Require individual staff accounts, strong authentication and MFA for privileged roles where available. Remove access promptly when a staff member leaves or changes role; prohibit shared administrator accounts.

Create append-only case events for creation, assignment, priority change, status change, message, attachment access, evidence action, escalation, decision, refund-provider event, appeal and closure. Record actor, timestamp, action, relevant before/after state and reason. Protect event history from ordinary agent edits. Notification delivery should be decoupled from case creation and review through a retryable outbox so a notification failure cannot erase a valid case or moderation decision.

The current admin review flow overwrites the latest report note/status rather than demonstrating a complete immutable case history. Do not assume the existing report table is a full case-management system.

## 12. Privacy, retention and user rights

Before release, publish an accurate, readable Privacy Notice and Terms, and explain data use at the point of collection. Explain who can see case details, what trip/location/payment records may be reviewed, whether a map or other external provider receives location data, and how long each category is retained.

Apply data minimisation:
- Do not collect identity documents for ordinary lost-property or app-support cases.
- Do not expose driver/passenger phone numbers when a relay is sufficient.
- Keep private investigation notes separate from customer-visible conversation.
- Do not retain attachments indefinitely by default.
- Keep access logs for sensitive evidence.
- Allow users to request access, correction or account closure through a documented process, subject to lawful retention obligations.

The current database review found safety reports linked to bookings and participants using cascading deletion behaviour. Legal and data-protection review is required before changing retention or account-deletion rules. Do not casually delete safety, payment or dispute evidence; equally, do not retain personal data forever without a defined lawful purpose and schedule. Preserve required financial records and incident evidence using a carefully designed retention process, with access restrictions and documented deletion when permitted.

## 13. AI assistance boundaries

An AI assistant may help users find help articles, identify the likely category, ask for missing non-sensitive details one at a time, translate or summarise a message, and draft a case summary for a human agent.

It must not:
- Claim a case has been reviewed when no human has done so.
- Promise response times or support availability that are not configured and staffed.
- Decide that a person is guilty or automatically impose a consequential sanction.
- Approve or deny a refund, initiate a payment or claim a refund is complete without authorised verified workflow.
- Claim an item has been found or returned without confirmation.
- Invent a driver, responder, booking, provider status or emergency action.
- Treat AI output as evidence or replace the original user statement.
- Close or dismiss a safety, conduct, payment or refund case without authorised human approval.

AI-generated summaries must be labelled as assistance, linked to the original messages and correctable by the case owner. Sensitive cases may require AI assistance to be disabled or limited.

## 14. Help articles and self-service

Start with short, mobile-readable articles:
- How driver-set fares and passenger acceptance work.
- How to identify the correct driver and vehicle before pickup.
- What to do if the driver or passenger does not arrive.
- How to cancel and what cancellation status means.
- How to check whether a payment is verified.
- How refund requests and provider confirmation work.
- How to report a safety or conduct concern.
- What the 112 emergency link does and does not do.
- How to report lost property.
- How driver verification and vehicle inspection work.
- How to protect account access and report suspicious activity.
- How to request account closure or correct personal information.

Articles must match the actual app behaviour and local operating rules. Do not publish a feature guide before the feature exists. Display a last-reviewed date and an owner for each article.

## 15. Operational readiness and pilot model

A support product is not ready because its screens exist. Before a city begins accepting public bookings, TIMOVO must document:
- The city and service types actually operating.
- Named support owner and backup.
- Published, staffed support hours and working channels.
- Safety escalation owner and tested emergency instructions.
- Case triage and assignment process.
- Payment reconciliation and refund responsibility.
- Lost-property handling procedure.
- Staff training, access review and confidentiality commitments.
- Case-quality review and appeal owner.
- Incident and support record retention schedule.
- A tested fallback for outages and inaccessible accounts.

A zero-cost, small pilot can begin with a clearly disclosed, manually monitored process only if real people are available to perform it. Use a controlled intake and tracking process with restricted access; do not collect highly sensitive evidence through an insecure personal inbox or public spreadsheet. If no one can monitor the queue, do not open that support channel or accept public trips on the assumption that someone will respond.

## 16. Metrics and service quality

Once cases are handled by real staff, measure:
- Cases by category, service and city.
- Time from submission to durable receipt.
- Time to human acknowledgement and first meaningful response.
- Time to resolution, with waiting time separately identified.
- Unassigned and overdue case count.
- Reopen and appeal rates.
- Refund requested versus provider-confirmed completion.
- Lost-property return confirmation rate.
- Safety escalation acknowledgement and action completion.
- Customer satisfaction from both passengers and drivers.
- Complaint outcomes, overturns and evidence-quality issues.
- Staff workload, repeat contacts and notification delivery failures.

Do not optimise only for fast closure. Monitor whether cases are being dismissed prematurely, whether one participant group receives systematically different treatment, and whether customers understand the actual outcome.

## 17. Phased implementation plan

### Phase A — Safe foundation and documentation
- Approve category definitions, case lifecycle, role model and escalation policy.
- Name operational owners and confirm what support channels can genuinely be staffed.
- Draft and review privacy, terms, refund, lost-property and conduct policies.
- Keep existing trip safety reporting intact while documenting its limitations.
- No production database or live payment changes as part of this specification.

### Phase B — Case tracking foundation
- Design additive case, message and append-only event records.
- Add server-side role checks and participant-scoped customer access.
- Build a customer-facing My Cases view and staff queue with assignment and pagination.
- Separate case persistence from notification delivery.
- Add audit logging, abuse controls and retention controls.
- Test migration rollback and existing-account compatibility.

### Phase C — Specialist workflows
- Add restricted safety investigation and appeals.
- Add lost-property relay and return confirmation.
- Add payment reconciliation and a verified refund workflow only after payment blockers are fixed.
- Add secure evidence attachments after storage controls and retention are ready.
- Add AI assistance only with the boundaries in Section 13.

### Phase D — Controlled city pilot
- Open only in a city/service with verified driver supply, vehicles, operations and support staffing.
- Test real case intake, acknowledgement, escalation, resolution and appeals with consenting test users before public use.
- Run incident and payment/refund tabletop exercises.
- Publish only the channels, hours and service targets that have been demonstrated.
- Review metrics and user feedback before expanding to another city.

## 18. Acceptance and launch gates

The support centre is not ready for public launch until all applicable checks pass:

- [ ] Passengers and drivers can create and retrieve their own case references.
- [ ] Case access is enforced server-side and tested against unrelated accounts.
- [ ] Customers can see status and safe updates without seeing internal notes or another user's private data.
- [ ] Every active case has an owner or monitored queue, with escalation for high-risk cases.
- [ ] Case history is append-only and notification failure cannot erase the case.
- [ ] Support hours and contact channels are staffed, tested and accurately disclosed.
- [ ] Emergency instructions clearly state that the current 112 link opens the dialler and is not TIMOVO dispatch.
- [ ] Conduct investigations support evidence, fair response, reasoned outcomes and appeals.
- [ ] Lost-property workflow protects contact details and records confirmed handover.
- [ ] Payment/refund workflow reconciles provider outcomes and does not promise unconfirmed refunds.
- [ ] Secure attachment access, file limits, audit and retention are tested before evidence uploads are enabled.
- [ ] Privacy notice, terms, consent and retention practices receive appropriate review.
- [ ] Staff permissions, individual accounts, MFA and access removal are tested.
- [ ] Existing accounts, bookings, messages, verification records, reviews and safety reports survive additive migrations.
- [ ] Pilot support staffing and city readiness are signed off before public trips are accepted.

## 19. Current-state statement

This document is a proposed product and operations specification only. It does not create a support desk, staff a response team, add a case-management database, provide live chat, create a lost-property relay, implement refund processing, or change emergency response capability.

The reviewed app currently has a basic trip safety-report submission and admin review foundation, two-way trip ratings, and a 112 dialler link with an explicit disclaimer. The reviews did not verify a staffed support operation, customer-facing case-status history, general support tickets, secure case attachments, a complete refund workflow or emergency dispatch. These limitations must remain clear until the relevant work is implemented, tested and operationally staffed.
