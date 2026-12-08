# TIMOVO Account, Login, Recovery and Profile Privacy Audit
Date: 2026-12-08
Repository: XpensiveMide/Timovo
Branch: feature/timovo-live-trip-map
Scope: Read-only review of feature-branch frontend and Supabase metadata/function definitions. No account records, credentials, sessions, profile rows, auth settings or storage objects were changed.

## Executive summary

TIMOVO has the main customer account flows in place: email/password registration and sign-in, email confirmation/resend, password-reset request, password update, and sign-out. New Auth users are automatically given a customer profile. Database protections prevent users from changing their own role or account creation timestamp.

There is one immediate functional defect: the frontend profile editor attempts to update `profiles`, but the authenticated database role currently has no UPDATE privilege on that table. The editor is therefore expected to fail when saving name, phone or avatar URL. The correct repair is a narrow, authenticated profile-update RPC or column-limited grant—not a broad table permission.

The public profile-photo bucket is intentionally public, so uploaded profile pictures should be treated as public content. Phone-number access is more restricted: the assigned-driver details RPC exposes a driver's phone to the customer on that driver's active trip, while the trip-counterpart profile RPC returns name/avatar/role/rating and does not return phone. Direct phone access is still a privacy-sensitive feature and should be paired with consent, masking or a clear notice.

Auth dashboard settings such as leaked-password protection, MFA enforcement, CAPTCHA, rate limits, session lifetime and redirect allow-list were not verified in this review. A previous auth review found leaked-password protection disabled and no enrolled MFA factors at that time; those dashboard settings must be rechecked before launch.

## Evidence reviewed

- Feature-branch `index.html`: registration, login, resend confirmation, password reset/update, sign-out, auth-state listener, profile editor and profile-photo upload.
- Supabase schema metadata and RLS policies for `profiles`.
- Profile triggers and profile/driver RPC definitions and execution grants.
- `profile-photos` bucket settings and Storage object policies.
- No account identifiers, personal profile values, passwords, tokens, session contents or uploaded images were inspected.

## Confirmed controls

1. Registration uses Supabase email/password sign-up.
2. Frontend requires a password of at least eight characters; actual server-side password policy was not confirmed here.
3. The interface handles email confirmation and allows a confirmation email to be resent.
4. Login uses email/password and displays a generic credential error for incorrect credentials.
5. Password reset uses an account-existence-neutral message: the user is told to check email if an account exists.
6. Password update is handled through Supabase Auth after the PASSWORD_RECOVERY event.
7. Sign-out calls Supabase Auth and reports an error if it cannot confirm sign-out.
8. Auth-state changes clear tracked trip-chat realtime channels when the signed-in user changes.
9. A database trigger creates a profile for each new Auth user with role set to customer. Client registration does not allow a user to choose an elevated role.
10. RLS on `profiles` allows authenticated users to read only their own profile row. No anonymous profile-table SELECT privilege was found.
11. Database triggers prevent profile role changes and changes to created_at through the profile editor.
12. The profile-photo bucket is configured for public reads, with a 5 MB limit and JPEG/PNG/WebP MIME allow-list. Upload/update/delete policies restrict writes to the authenticated user's own folder.
13. `get_trip_counterpart_profile` checks that the caller is a participant in the specified accepted, arrived, in-progress or completed booking. It returns limited counterpart fields: name, avatar URL, role, driver verification flag (for the customer viewing a driver), and rating aggregate.
14. `customer_get_assigned_driver_details` checks booking ownership and active trip status before returning assigned driver details, including phone number and vehicle details. It does not permit anonymous execution.

## Findings and recommended repairs

### 1. Profile editor cannot update profile — P0 functional defect
The frontend runs:
`profiles.update({full_name, phone, avatar_url}).eq("id", currentUser.id)`.
The authenticated database role has SELECT but does not have UPDATE privilege on `public.profiles`. RLS has an own-row UPDATE policy, but RLS alone cannot grant a missing SQL privilege. As configured, the browser's profile save is expected to fail.

**Repair:** implement a SECURITY DEFINER profile-update RPC with empty search_path that derives the user ID only from `auth.uid()`, accepts only allowed fields, validates name/phone/avatar URL length and format, and cannot modify role, created_at or other system fields. Grant EXECUTE only to authenticated users. Alternatively use narrowly scoped column-level UPDATE grants after verifying the exact column permissions. Do not grant unrestricted UPDATE on the entire table.

**Acceptance:** a signed-in user can update only their own name, phone and avatar; cannot update another user's profile, role, account ID or created_at; unauthenticated callers fail.

### 2. Public profile photos are not private — P1 privacy expectation
The `profile-photos` bucket has public=true and a public SELECT policy. Anyone with an object's URL can retrieve that image. The frontend uses getPublicUrl and stores the URL on the profile.

**Repair:** clearly tell users profile photos are public to people who can see their trip profile. If private photos are desired, migrate to a private bucket and issue short-lived signed URLs only to authorized trip participants. Do not silently change bucket visibility because existing image URLs may be in use.

### 3. Profile update has no explicit privacy/consent explanation — P1
The profile editor asks for full name, phone and photo but does not explain which details are visible to a trip counterpart. The counterpart-profile RPC returns name/avatar/role/rating, while the active assigned-driver details RPC returns the driver's phone to the passenger.

**Repair:** add concise field-level privacy explanations and a clear notice before enabling direct phone contact. Consider masked calling or an explicit contact-consent flow. Keep customer phone access to drivers similarly scoped and avoid exposing phone numbers in general profile reads.

### 4. Direct phone contact needs an explicit product decision — P1
The assigned-driver RPC exposes the driver's phone number to the assigned customer for an active trip, and the UI provides a telephone link. This is scoped to a booking and active trip, which is better than public exposure, but it still discloses a personal number and there is no visible relay or consent step in the reviewed flow.

**Repair:** prefer a masked call relay if a no-cost/affordable supported option becomes available; otherwise clearly explain the disclosure, limit the access window, and remove access promptly when the trip ends or is cancelled. Do not claim calls are masked until implemented.

### 5. Auth state refresh and error handling need resilience tests — P1
The auth-state listener schedules refreshAccount with setTimeout and clears chat channels on user change. The refreshAccount path calls getUser but does not visibly surface a getUser error before using data.user. No explicit network-reconnect/session-expiry UX was identified in the reviewed account path.

**Repair:** handle getUser errors explicitly, render a safe signed-out/connection state, and test token refresh, expired sessions, offline recovery, multiple tabs and sign-out during an active trip. Ensure all user-specific realtime channels and cached UI data are cleared on sign-out or account switch.

### 6. Password and account protection settings are not fully verified — P0 release gate
The frontend's eight-character minimum is not evidence of the Auth server's effective password policy. Dashboard controls for leaked-password protection, MFA, CAPTCHA/bot protection, rate limits, OTP expiry, session lifetime and allowed redirect URLs were not accessible through the reviewed metadata. The earlier auth review reported leaked-password protection disabled and no verified MFA factors at that review time.

**Repair:** inspect current Supabase Auth settings in the dashboard before launch. Enable leaked-password protection where supported, configure strong server-side password rules, rate limits and CAPTCHA/bot protection, constrain redirect URLs to approved TIMOVO domains, and require MFA for administrator accounts. Reconfirm these settings rather than assuming prior state remains unchanged.

### 7. Account deletion and data export are not represented — P1 policy gap
No account deletion, deactivation or data export control was identified in the reviewed account UI. This review did not inspect all legal retention requirements or every backend function.

**Repair:** define a safe account closure and data access/export process. Preserve legally necessary trip/payment/safety evidence with access controls and retention rules; do not cascade-delete records required for disputes or legal obligations. Explain the process to users.

### 8. Customer-only default profile is a sound baseline, but role lifecycle needs governance — P1
New users are created with role customer, and database triggers block self-service role changes. Driver onboarding is a separate application in the drivers table. This is a good privilege boundary. Continue to keep driver/admin roles out of user-editable profile metadata and require server-side admin approval for any privileged role change.

## Required acceptance tests

1. Registration creates a customer profile only; a user cannot self-register as driver or administrator by changing request metadata.
2. Unconfirmed users cannot access protected booking/driver functions.
3. Confirmation resend and password reset do not reveal whether an email is registered.
4. Password reset succeeds only through a valid recovery flow and approved redirect URL.
5. Server-side password policy rejects weak passwords even if the browser is bypassed.
6. Profile save succeeds through a restricted update path and changes only the signed-in user's permitted fields.
7. A user cannot read or modify another user's profile row through direct REST requests.
8. Role, created_at and other system fields remain immutable to ordinary users.
9. Public profile photo behavior is clearly disclosed; if private mode is chosen, only authorized participants can retrieve short-lived URLs.
10. A customer can retrieve assigned driver phone only for their own active assigned trip; unrelated users, other bookings and completed/cancelled trips are denied.
11. Trip counterpart profile data remains limited to the fields required for the trip and is unavailable to non-participants.
12. Sign-out/account switch clears all trip-specific channels and cached personal UI.
13. Administrator MFA and current Auth dashboard protections are verified before production launch.
14. Account closure/export and retention processes are documented and tested.

## Release gate

NO-GO for a polished public launch until the profile update permission defect is fixed safely, current Auth dashboard protections are verified, and phone/photo privacy disclosures are settled. The core login/recovery flows exist, but dashboard security settings were not verified. This report is documentation only; no production resources or account settings were modified.
