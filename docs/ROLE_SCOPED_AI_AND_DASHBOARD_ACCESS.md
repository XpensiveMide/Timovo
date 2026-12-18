# TIMOVO dashboard and AI access contract

## One AI system, three private assistants

TIMOVO uses one shared AI service/model with role-specific instructions and three separate dashboard experiences:
- Passenger AI exists only inside the signed-in passenger dashboard and gives passenger booking, service, trip-preparation and safety guidance.
- Driver AI exists only inside the signed-in driver dashboard and gives driver onboarding, trip-preparation, safe-driving, professional-conduct and app guidance.
- Admin AI exists only inside the verified administrator dashboard and gives operational planning and platform-management guidance. Administrator AI requires the existing administrator allow-list and AAL2/MFA check.

There is no AI chat, AI entry point, AI prompt or AI-guidance widget on the public website. Public recruitment information remains available without an AI assistant.

## Access boundaries

- Passenger identities cannot open driver or administrator workspaces or call their AI modes.
- Driver identities cannot open passenger or administrator workspaces or call their AI modes.
- Only allow-listed administrators with verified AAL2 may open the administrator workspace or call Admin AI.
- UI visibility is presentation only. The AI endpoint independently verifies the bearer session and requested role on every request.
- Passenger and booking modes reject driver and administrator identities. Driver mode requires the caller's own driver row and rejects administrator identities. Admin mode requires admin membership and AAL2.
- Unknown, public and unauthenticated AI requests are rejected.
- AI provides guidance only. It cannot claim to execute bookings, payments, dispatch, approvals, refunds or other account actions unless a separately authorised workflow actually performs them.

## Implementation and release safety

- Keep existing Supabase RLS and server-side authorisation checks; do not rely on hiding dashboard HTML.
- Preserve existing user accounts, role assignments, MFA configuration and production data.
- Verify role-specific UI placement, direct endpoint denial for missing/wrong-role sessions, and dashboard isolation in tests.
- Preview and isolated CI tests only until the candidate passes review. Do not deploy to production or apply migrations as part of this change.
