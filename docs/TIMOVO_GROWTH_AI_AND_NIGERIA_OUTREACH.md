# TIMOVO Growth AI and Nigeria-wide outreach

## Goal

Build a responsible AI-assisted growth system that introduces TIMOVO to Nigerians nationwide and attracts passengers, drivers, vehicle owners, logistics/delivery businesses, corporate customers and strategic partners. This is a growth and communications capability, not unsolicited bulk messaging.

## Audience groups and tailored journeys

1. Passengers: explain ride booking, delivery/logistics options, safety, transparent trip information and how to get started.
2. Professional drivers and prospective drivers: explain driver applications, verification, vehicle requirements, operating rules, service areas and how to join.
3. Private vehicle owners and fleet owners: explain legitimate driver/fleet participation options and requirements; never promise guaranteed earnings.
4. Vehicle sellers/dealers and automotive businesses: invite relevant businesses to explore lawful partnerships and customer referrals; do not imply TIMOVO is a vehicle marketplace unless that product is approved.
5. Logistics, courier and delivery companies: explain potential delivery/fleet partnerships, coverage, operational requirements and a clear contact path.
6. Corporate organisations, schools, hotels, hospitals and other institutions: introduce staff transport, scheduled transport and business delivery use cases where supported.
7. Community groups, associations, creators and media: offer accurate press/brand information and referral opportunities.
8. General Nigerian public: clear brand awareness, service availability and how to join or express interest.

## Growth AI capabilities

- Maintain one approved brand/product knowledge base: TIMOVO mission, service catalogue, current operating cities, actual launch status, pricing rules, safety policies, driver requirements, FAQs and approved claims.
- Generate channel-specific copy, campaign plans, image/video briefs, short-form scripts, landing-page variants, FAQs and partner outreach drafts.
- Adapt language and tone for Nigerian audiences and relevant local languages only when reviewed for accuracy.
- Segment audiences by stated interest, location at an appropriate coarse level and consent; do not infer sensitive traits.
- Maintain a CRM-style prospect and partner pipeline with source, organisation, contact permission, status, owner, follow-up date and opt-out/suppression state.
- Track referral links and campaign attribution, registrations, completed driver applications, approved drivers, booking conversion, active users and partner leads.
- Summarise performance and recommend experiments; do not fabricate reach, conversions, testimonials or market claims.

## Channels and integrations

Potential channels include Instagram, Facebook, TikTok, YouTube, Google Search, WhatsApp Business, email, SMS, partner websites, community associations, radio/press and in-person business outreach. Each requires the relevant account, API/product access, platform policy compliance and often business verification. Do not promise automatic publishing or advertising on every platform until each integration is connected and tested.

Use official advertising/marketing APIs and approved scheduling integrations where available. Human approval is required for initial connection, campaign publication, targeting, creative claims and spend. Organic scheduling and paid advertising are separate workflows. Paid campaigns must have explicit budget caps, billing-owner approval, geographic/service-availability checks and a kill switch.

## Responsible outreach

- No scraped personal phone lists, purchased contact databases of unclear provenance, unsolicited WhatsApp blasts, deceptive messages or repeated unwanted contact.
- Contact businesses through published business enquiry channels or contacts who have consented to receive partnership communications.
- For email/SMS/WhatsApp campaigns, capture the source and lawful permission/consent, identify TIMOVO clearly, provide an easy opt-out, honour suppression lists promptly and respect applicable Nigerian law and platform rules.
- Use rate limits, deduplication, quiet hours and complaint monitoring.
- Never imply TIMOVO is available in a city for live rides unless dispatch and support are actually operational there. Nationwide awareness and driver recruitment may run ahead of city-by-city service activation, with the distinction stated clearly.
- Do not promise guaranteed driver income, instant rides, insurance, payment protection or logistics coverage unless verified and approved.
- Do not let AI independently send mass campaigns or spend advertising money without authorised approval.

## Staged rollout

### Stage 1 — no-cost foundations
- Build an approved TIMOVO brand and product knowledge base.
- Create audience-specific campaign templates and partner invitation drafts.
- Prepare a public interest/driver/business partner enquiry funnel using existing site capabilities where safe.
- Generate organic content calendars and track manual publishing/results.
- Recruit early interest across Nigeria while clearly labelling service availability.

### Stage 2 — consent-based outreach and CRM
- Add contact records, consent/source fields, opt-outs, suppression, deduplication and follow-up tasks.
- Add partner pipeline and referral attribution.
- Integrate one official channel at a time after account ownership and API permissions are confirmed.

### Stage 3 — approved automation
- Schedule organic posts through connected official APIs.
- Send opt-in email/SMS/WhatsApp updates with compliance controls.
- Add analytics, experiments, conversion tracking and automated recommendations.
- Add paid advertising only with an approved spend limit and human confirmation.

### Stage 4 — scalable growth operations
- Add campaign orchestration across verified channels, regional/localised creative, partner programmes and fraud-resistant referral tracking.
- Provide admin reporting and AI-assisted optimisation, with audit logs and access controls.

## Public driver and business partnership interest funnel

- The homepage keeps its two primary actions: book a ride and apply to become a driver. The driver CTA continues into the existing authenticated application and verification workflow.
- A discreet "Business & fleet partnerships" link now lets a visitor create/sign in to a TIMOVO account and then opens a prefilled partnership enquiry in the existing customer support centre.
- Partnership enquiries are inbound requests submitted by the account holder. The admin inbox receives them through the existing support-case system; no external contact list is collected and no outbound message is sent.
- A small database migration extends the support-case category constraint with `partnership`. It is staged in the feature branch only and has NOT been applied to production.
- This initial flow does not yet provide a standalone public business form, marketing opt-in, CRM synchronisation or automated follow-up. Those require separate consent and privacy design.

## Admin governance and privacy

Growth AI should be an admin-only capability inside the protected Control Tower. It must not be exposed to passenger or driver assistants except for general, non-sensitive information. Admin actions use server-side permissions, least-privilege integrations, audit logs and human confirmation for publishing, contacting lists or spending money. Store only necessary prospect information, protect it with access controls and apply retention/deletion policies.

## Success measures

Measure qualified leads, consent rate, opt-out/complaint rate, cost per qualified lead, driver application completion, driver approval, active drivers by city, passenger registration, first completed booking, repeat usage, partner conversion and campaign-attributed growth. Report actual denominators and date ranges; distinguish awareness from operational availability.

## Initial Admin Control Tower interface

The first draft-only campaign composer is implemented in the protected Admin Control Tower:
- Audience segments include all Nigerians, passengers, professional/prospective drivers, private/fleet vehicle owners, logistics/delivery businesses, corporate/institutional customers, automotive businesses, and community/creator/media groups.
- Channel/format choices include multi-platform packs, Instagram/Facebook, TikTok, YouTube, WhatsApp Business, email, SMS, business partnership letters and Google Search campaign drafts.
- Admin can specify campaign geography and objective, add a brief, and ask the authenticated Admin AI to generate a campaign pack.
- Generated copy appears in the Admin-only workspace. Inputs and generated conversation are cleared when administrator access is revoked.
- The composer is draft-only. It has no publish/send integration, no CRM contact database, no bulk messaging and no advertising-spend capability. It does not send or store outreach to any external audience.

## Partner and audience pipeline — initial implementation

The Admin Control Tower now includes a private partner/audience register:
- Segments include prospective drivers, vehicle/fleet owners, logistics and automotive businesses, corporate organisations, community/media, passenger interest and strategic partners.
- Each record captures the organisation/contact label, optional contact person and contact channel, source, permission basis and evidence, status, internal notes and optional follow-up date.
- Individuals require explicit opt-in evidence. Relevant business organisations may be recorded when the published business enquiry channel and source are documented. A published business contact is not treated as permission for bulk marketing.
- Admin can filter by audience and pipeline stage, update qualification/contact/meeting/partner/converted/not-interested/suppressed status, and set a follow-up date.
- The proposed database migration creates private tables with RLS enabled, no direct anon/authenticated table grants, MFA-checked admin RPCs, bounded list results and a status audit log.
- The migration is a draft in the feature branch only. It has NOT been applied to the production Supabase project. Database replay, migration review and backup/restore validation remain release gates.
- The pipeline does not send email, SMS, WhatsApp, calls or bulk outreach. A status such as "contacted" is an admin-maintained record, not proof that TIMOVO sent a message.

## Driver recruitment management — state triage

- The existing administrator driver application workspace now includes an aggregated state-by-state recruitment view.
- Each state card shows applicant totals, pending/approved/rejected counts, applicants with no vehicle arranged, and pending applications older than seven days.
- Selecting a state applies the existing state filter to the driver application list. Applications without a recorded state are shown separately and cannot trigger an inaccurate state filter.
- The existing secure contact workspace and append-only follow-up history remain the place to record outreach. This addition does not reveal applicant phone numbers in the summary or alter driver approval.
- Age is a review reminder only; it does not automatically approve, reject or deprioritise an applicant.

## Recruitment and growth analytics

- The protected Control Tower now includes aggregated analytics for driver records by verification status, driver operating-state distribution, recruitment-only towns by state, partner pipeline by status and audience, and due/overdue follow-ups.
- The panel displays counts and coarse state-level groupings only; it does not return business contact names, phone numbers, email addresses or other private lead details.
- The analytics RPC calls the administrator MFA assertion and checks the administrator allow-list on every request. Execution is granted only to authenticated users; public and anonymous execution is revoked.
- Driver verification status is a record status, not a guarantee that the driver is dispatch-ready. Recruitment-only towns are not live ride areas.
- Migration `20261218040000_add_admin_growth_analytics.sql` depends on the Growth contact pipeline migration and is staged in the feature branch only. It has NOT been applied to production.

## Current status

This is the approved product direction and implementation specification. It does not mean social accounts are connected, campaigns are running, messages have been sent, advertising has been purchased or Growth AI is live. Start with a no-cost organic and partner-outreach foundation; do not alter production data or spend money without explicit authorisation.
