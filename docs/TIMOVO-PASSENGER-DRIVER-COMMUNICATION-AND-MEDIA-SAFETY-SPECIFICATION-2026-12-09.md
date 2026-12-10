# TIMOVO Passenger and Driver Communication System Specification

Date: 2026-12-09  
Repository: `XpensiveMide/Timovo`  
Branch: `feature/timovo-live-trip-map`  
Status: Product, privacy and operational specification — proposed, not implemented  
Scope: In-app trip chat, masked voice calling, voice notes, optional video, safety controls, consent, retention, abuse reporting and technical rollout.

## 1. Purpose and product principles

TIMOVO communication should help a passenger and an assigned driver coordinate a legitimate booking without forcing either person to expose a private phone number or move the conversation to an uncontrolled channel.

The system must follow these principles:

1. **Booking-bound access:** communication is available only to the authenticated passenger and the driver assigned to that booking, subject to the booking state and safety restrictions.
2. **Privacy by default:** do not reveal personal phone numbers, email addresses, home addresses, identity documents or unrelated account details.
3. **Safety before convenience:** no feature should encourage a driver to type, hold a phone or watch video while driving.
4. **User choice:** voice notes, calls and video are optional; text and a safe no-contact option remain available.
5. **No covert recording:** do not record calls or video by default. Any future recording requires a separate, explicit, lawful, purpose-limited consent and a reviewed retention process.
6. **Honest reliability:** show connection and delivery state accurately. A sent message is not proof it was read; a ringing call is not proof it was answered.
7. **Human accountability:** AI may help translate or summarise with user consent, but must not impersonate a person, silently monitor private conversations, or decide consequential safety or account sanctions.
8. **Backward-compatible delivery:** add new communication capabilities without deleting or rewriting existing messages, accounts, bookings, reviews, verification records or safety evidence.

This document is a design specification. It does not mean TIMOVO currently has working voice notes, in-app voice calls, video calls, number masking, push notifications or a staffed safety desk.

## 2. Communication channels and rollout order

| Channel | Intended use | Proposed availability |
|---|---|---|
| Structured trip updates | Driver arriving, pickup clarification, delay, safe meeting point | First |
| In-app text chat | Short booking-related messages | First |
| Pre-approved quick replies | “I’m at the pickup point”, “Please confirm the gate”, “I’m delayed” | First |
| Voice notes | Hands-free-friendly short clarification when safely stopped | Later |
| Masked voice call | Urgent coordination without disclosing personal numbers | Later, after provider and legal review |
| Video call | Optional identity/meeting-point clarification while both parties are stationary | Last; only if a demonstrated need and safe provider design exist |

Do not build every media channel at once. Start with reliable, booking-scoped text and quick replies. A broken or insecure video feature is worse than no video feature.

## 3. Who may communicate and when

### Passenger
- May communicate with the driver assigned to the passenger's own booking.
- May see the communication entry point only for a valid booking.
- May report, mute or end contact without losing access to essential trip status and emergency instructions.
- Must not be able to search for or message arbitrary drivers.

### Driver
- May communicate with the passenger for an assigned booking only.
- Must not be able to browse passenger phone numbers or message passengers from unrelated bookings.
- Must not be penalised solely for declining an unsafe or distracting call while driving.
- Must not use trip contact details for marketing, personal contact, harassment or post-trip solicitation.

### Booking lifecycle
- Before driver assignment: no direct passenger-to-driver chat.
- Assigned / accepted: text coordination can become available.
- Active trip: booking-scoped communication remains available, with driver-distraction restrictions.
- Completed or cancelled: stop new live calls and new trip chat messages after a short, defined operational grace period; retain the existing authorised history only for a reviewed retention period and legitimate support/dispute purposes.
- Reassignment: immediately revoke the former driver's access to new messages and calls. Do not expose later conversation to the former driver.
- Safety case: preserve only the relevant evidence under restricted case access and a documented legal/retention policy.

The precise grace period and retention duration must be decided after legal, operational and privacy review. Do not invent a retention promise in the app before it is implemented.

## 4. Text chat requirements

The first communication release should include:

- A conversation attached to one booking, with immutable booking and participant references.
- Server-derived participant identity; never trust a client-supplied user ID to grant access.
- Text length limits, rate limits, abuse throttling and safe rendering.
- Message timestamps and clear pending/sent/failed delivery states where technically available.
- A retry action that does not create duplicate messages.
- Unread indicators based on authoritative unread state, not only a small client-loaded page.
- Pagination and bounded history loading.
- Report-message and report-conversation actions.
- A clear warning not to share passwords, verification codes, bank details or unnecessary sensitive information.
- No executable attachments, HTML rendering, script links or automatic opening of untrusted files.
- A safe way to communicate pickup details without posting a home address publicly.

Messages must be treated as untrusted user content. Render as text, validate on the server, and never interpolate message content into executable HTML.

## 5. Quick replies and driver distraction

Provide short, optional templates such as:
- “I have arrived at the pickup point.”
- “Please confirm the pickup landmark.”
- “I am delayed; I will update you when safe.”
- “Please wait in a safe, public location.”
- “I cannot safely respond while driving. I will reply when stopped.”

Quick replies must not imply a driver has arrived unless the trip state confirms it. They must not auto-send without a clear user action.

For drivers:
- Disable or defer typing-heavy actions while the trip is in progress where feasible.
- Do not require interaction while moving.
- Offer an optional safe-stopped workflow; do not use unreliable browser motion detection as the sole safety control.
- Do not make incoming call or message alerts so intrusive that they distract from driving.
- Provide clear guidance: pull over legally and safely before reading, typing, recording or answering.

For passengers:
- Encourage waiting in a safe place and not approaching a moving vehicle.
- Do not encourage passengers to pressure drivers to speed, stop illegally or use a phone while driving.

## 6. Voice notes

Voice notes are a later-stage feature, not a launch dependency.

Requirements:
- Explicit press-to-record and stop controls; no background or always-on microphone.
- Visible recording state, duration and cancel/delete-before-send option.
- Ask for microphone permission at the moment the user chooses to record, with a plain-language explanation.
- Enforce server-side duration, file-size, codec and MIME limits; do not trust filename or browser-provided MIME alone.
- Store media in a private bucket with short-lived, authorised playback links.
- Only the booking participants and specifically authorised support staff may access the recording.
- No public media URLs, permanent share links or unrestricted bucket listing.
- Apply malware/content scanning where supported before making media playable.
- Define deletion, retention, legal hold and user-request processes before enabling the feature.
- Provide text as an alternative for users who cannot or do not want to record audio.

Voice notes must never be described as end-to-end encrypted unless the complete system has been independently designed and verified to provide that property.

## 7. Voice calling and phone-number privacy

If masked calling is introduced:
- Use a vetted calling provider and a server-side call-creation service.
- Never expose provider secrets or private phone numbers in browser code, logs or analytics.
- Authorise each call against the booking, participant, booking state and rate limits.
- Use temporary, booking-scoped relay numbers or provider tokens where supported.
- Expire relay access promptly after the booking ends or is reassigned.
- Prevent arbitrary outbound calls, call forwarding abuse and repeated unwanted contact.
- Display who is calling and which booking the call relates to.
- Provide mute, end-call, report and block controls.
- Explain that the telecom provider may process call metadata and that number masking does not guarantee anonymity.
- Publish only the calling hours and support coverage TIMOVO can actually operate.

A call should not automatically connect to emergency services. In immediate danger, the app must clearly instruct users to contact the appropriate local emergency service directly. The existing emergency control has been reviewed as a phone-dialler shortcut to 112, not a TIMOVO dispatch service.

## 8. Optional video calls

Video is the highest-risk and lowest-priority channel in this plan.

Do not enable it until TIMOVO can demonstrate:
- A real user need that cannot be met more safely by text or masked voice.
- Explicit call acceptance by both parties; no unsolicited camera activation.
- Camera and microphone indicators controlled by the operating system/browser.
- No recording or screenshots by TIMOVO by default; explain that the platform cannot guarantee another participant will not use an external recording method.
- A vetted provider, secure short-lived room tokens and booking-scoped access.
- No persistent room that can be re-entered after the booking ends.
- Strong abuse reporting, immediate call termination and account safety procedures.
- A clear stationary-only instruction; never encourage video interaction while driving.
- Privacy review of provider processing, metadata, cross-border transfers, retention and subprocessors.
- Accessibility alternatives for users who cannot or do not want to use video.

Video must not be used as a substitute for formal driver identity verification, vehicle approval or passenger vehicle confirmation.

## 9. Privacy, permissions and data handling

Before enabling each channel, show a concise notice explaining:
- What data is collected (message text, media, call metadata, device permissions as applicable).
- Why it is needed and which booking participants can see it.
- Which service providers process it.
- Whether it may be used in a safety or dispute investigation.
- How long it is retained, how deletion requests are handled and what legal exceptions may apply.
- Which optional permissions can be declined without blocking unrelated app functions.

Separate necessary service terms from optional microphone/camera permissions. Do not bundle all permissions into one checkbox.

Do not collect contacts, call logs, microphone audio or camera video in the background. Do not use message content for advertising. Do not expose private conversation content to employers or corporate travel administrators. Company reporting should remain limited to the business information needed for billing and operations, consistent with the corporate transport specification.

The existing privacy review found no visible privacy notice/terms entry point in the reviewed app and no clearly identified public-schema consent record by name scan. Resolve the privacy-notice and consent foundations before enabling new media collection.

## 10. Abuse prevention and user controls

Provide accessible actions to:
- Report a message, call or video session.
- Block or mute contact where compatible with an active booking's essential safety communications.
- End a call immediately.
- Report harassment, threats, sexual misconduct, discrimination, impersonation, scams or requests to pay off-platform.
- Preserve relevant evidence for a restricted investigation.
- Appeal material account or conduct decisions through a fair process.

Rules:
- Do not silently suppress a safety report because a user blocked the other participant.
- Blocking must not prevent access to emergency instructions or essential booking status.
- Do not reveal the reporter's identity to the reported party where doing so creates a safety risk, unless disclosure is legally required and reviewed.
- Do not treat an AI-generated abuse score as proof.
- Human reviewers must assess consequential sanctions, with evidence, reasons and an appeal path.
- Restrict support access to the minimum relevant conversation segments; log staff access.

## 11. Technical architecture and access control

Recommended architecture:
1. Client requests a conversation or media action using its authenticated session and booking reference.
2. Server verifies the caller is the booking passenger or currently assigned driver and checks the booking lifecycle.
3. Server creates a scoped conversation/call/media authorisation; it never accepts participant identities or privileges solely from the client.
4. Database policies restrict message rows to the current authorised participants and approved support workflow.
5. Private media storage uses server-authorised short-lived URLs and no public bucket access.
6. Reassignment, cancellation and completion events revoke access to new live communication.
7. Rate limits, abuse controls and audit events are enforced server-side.
8. Provider webhooks are authenticated and idempotent; failed provider events do not silently create false call/message states.

Before schema changes, inspect the live schema and existing messages implementation again. Prefer additive tables/columns and new guarded RPCs or Edge Functions. Do not rename or repurpose existing message columns without a migration and data-preservation plan. Do not weaken RLS or broad grants to make chat easier.

## 12. AI assistance boundaries

Potential future AI features:
- Optional translation of a message before sending.
- Optional transcription of a voice note after the user requests it.
- Suggested polite quick replies.
- Summaries for a user who explicitly requests a summary of their own booking conversation.

Safeguards:
- Show the original and generated text side by side; the user edits and sends.
- Never send AI-generated content automatically.
- Never claim a translation is perfect or legally authoritative.
- Do not use AI to impersonate a passenger, driver, support agent or emergency responder.
- Do not use private messages to train a model without a separate valid legal basis and transparent choice.
- Do not give an AI unrestricted access to all user conversations.
- AI does not assign drivers, change fares, approve refunds, determine guilt or close safety cases.
- Use a cost ceiling and abuse controls before connecting any paid model provider.

## 13. Reliability, accessibility and low-connectivity behaviour

- Show connection state and message failure clearly.
- Queue only safe, non-sensitive message retries locally and encrypt local storage where feasible.
- Do not display an unsent message as delivered.
- Avoid duplicate sends when a user retries after a network timeout.
- Support screen readers, scalable text, clear focus order and large touch targets.
- Provide text alternatives to audio/video.
- Keep the core booking status usable when chat or a media provider is unavailable.
- Do not rely on push notifications as the only way to receive critical booking updates.
- Do not claim background call or location reliability that the mobile browser cannot guarantee.

## 14. Rollout plan

### Phase 0 — prerequisites
- Complete full database, authentication and Storage backup/restore testing when appropriate tooling is available.
- Review existing message schema, RLS, realtime subscriptions and notification reliability.
- Publish reviewed privacy notice and terms; establish consent/version records.
- Define support ownership, abuse escalation, retention, evidence access and legal process.
- No new media collection in this phase.

### Phase 1 — safer text communication
- Add booking-scoped text chat and quick replies.
- Verify participant access, reassignment revocation, rate limits, pagination and audit behaviour.
- Test on low-end mobile devices and unstable networks.
- Preserve existing messages and booking history.

### Phase 2 — voice notes
- Select and assess private storage and media-processing provider.
- Implement explicit microphone permission, strict limits, authorised playback and deletion controls.
- Run abuse, access-control and storage-leak tests.

### Phase 3 — masked voice calls
- Select a compliant calling provider and confirm Nigerian availability, cost, number masking and data-processing terms.
- Implement booking-bound temporary relay and event reconciliation.
- Test call termination, reassignment, provider outage and unwanted-contact controls.

### Phase 4 — video evaluation
- Proceed only after evidence of need, legal/privacy review, provider assessment and operational safety approval.
- Keep disabled by default until all release gates pass.

## 15. Release acceptance gates

Do not release a communication channel unless all applicable checks pass:

- [ ] Only the passenger and currently assigned driver can access the booking conversation.
- [ ] A reassigned driver immediately loses access to new messages, calls and media.
- [ ] Users cannot enumerate bookings, users, phone numbers or media objects.
- [ ] RLS, server-side authorization and storage access tests pass for owner, participant, non-participant and admin roles.
- [ ] No provider secrets or private phone numbers are exposed in client code or logs.
- [ ] Message content is safely rendered and server-validated.
- [ ] Retry and webhook handling are idempotent.
- [ ] Rate limits and abuse reporting are tested.
- [ ] Users can decline microphone/camera permissions and continue using unrelated core services.
- [ ] Driver-distraction guidance is clear and no workflow requires interaction while moving.
- [ ] Privacy notice, consent, retention, deletion and support processes are implemented and reviewed.
- [ ] Staff access to private communications is least-privilege and audited.
- [ ] Outage behaviour is honest; chat failure does not corrupt trip state.
- [ ] Existing accounts, messages, bookings, ratings, verification and safety records remain intact.
- [ ] Pilot support and escalation are genuinely staffed before any support promise is displayed.

## 16. Current-state statement

The current reviewed TIMOVO application has trip-related messaging and notifications, but the reviewed code and active Edge Function inventory do not demonstrate implemented voice notes, in-app masked voice calls, video calling or an AI communication service. The app also needs privacy-notice and consent foundations. Existing messages, booking access controls and notifications require regression testing before a new chat interface is released.

This specification is documentation only. No application code, database schema, messages, storage objects, provider account, user account, production setting or deployment was changed.
