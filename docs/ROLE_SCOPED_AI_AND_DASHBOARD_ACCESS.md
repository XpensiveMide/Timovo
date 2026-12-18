# TIMOVO dashboard and AI access contract

## One AI system, three private assistants

TIMOVO uses one shared AI service/model with role-specific instructions and three separate dashboard experiences:
- Passenger AI exists only inside the signed-in passenger dashboard and gives passenger booking, service, trip-preparation and safety guidance.
- Driver AI exists only inside the signed-in driver dashboard and gives driver onboarding, trip-preparation, safe-driving, professional-conduct and app guidance.
- Admin AI exists only inside the verified administrator dashboard and gives operational planning and platform-management guidance. Administrator AI requires the existing administrator allow-list and AAL2/MFA check.

There is no AI chat, AI entry point, AI prompt or AI-guidance widget on the public website. The public homepage has two primary actions only: **Book a ride** and **Apply to become a driver**. A small Sign in link remains available for returning users.

## Strict account separation

- A normal passenger account has passenger access only.
- An approved driver account has driver access only.
- An administrator is a separate role and can access only the administrator Control Tower after the existing MFA/AAL2 gate.
- Passenger accounts cannot open driver or administrator workspaces or call their AI modes.
- Driver accounts cannot open passenger or administrator workspaces or call their AI modes.
- The UI hides other workspaces, but the server independently verifies the user's bearer session and role on every AI request.
- Passenger and booking AI reject driver and administrator identities. Driver AI requires the caller's own driver record and rejects administrator identities. Admin AI requires admin membership and AAL2.
- Unknown AI modes and unauthenticated AI requests are rejected.

## Applying for another role

- A passenger can apply to become a driver from the public Apply to become a driver action. The user keeps passenger-only access while the application is pending. Once the application is reviewed and the driver record is approved, the account becomes driver-only.
- A driver who wants passenger access must submit a separate role-change request. TIMOVO must approve it before passenger workspace access is enabled. A driver must not gain passenger access merely because a browser preference or local-storage value says passenger. The driver-to-passenger request and admin approval interface is a follow-up feature; do not present it as available until it is implemented and tested.
- If simultaneous approved roles are introduced later, a small Switch Workspace control should appear only after the additional role is explicitly approved. At any moment only the selected role's dashboard, records and AI assistant may be rendered.

## Public website

- The public site contains a concise brand introduction, Book a ride and Apply to become a driver.
- Sign in is a small secondary link for existing users, not a large public section.
- No public AI assistant, AI chat, AI prompt or AI widget appears anywhere on the public website.

## Release and data safety

Do not deploy this draft or apply database migrations to production until automated checks pass and the additional-role approval workflow is designed and tested. Preserve existing accounts, driver applications, bookings, documents, profile data and admin access.
