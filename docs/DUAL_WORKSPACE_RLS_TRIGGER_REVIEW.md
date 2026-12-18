# Dual-Workspace RLS, Trigger and Visibility Review

Read-only live database audit on 2026-12-16. No policies, triggers, functions or data were changed.

## Booking and driver-offer policies

### Passenger booking INSERT
Policy: `Passenger accounts create their own pending bookings`

Current WITH CHECK requires:
- `customer_id = auth.uid()`
- `status = 'pending'`
- `driver_id IS NULL`
- caller has no row in `public.drivers`
- caller has no row in `public.admin_users`

The driver-row exclusion is the dual-workspace blocker. A future replacement should remove only the driver-row exclusion for non-admin users. Keep owner, pending status, unassigned driver and explicit admin exclusion.

### Driver offer INSERT
Policy: `Approved drivers create offers`

Requires `driver_id = auth.uid()` and an own driver row with `verification_status='approved'` and `is_available=true`. Keep this as a separate driver capability. Additional current offer checks and driver eligibility remain in the surrounding RPC/trigger path.

### Driver application INSERT
Policy: `Non-admin users can request driver registration`

Requires `id=auth.uid()`, `verification_status='pending'`, `is_available=false`, and no admin membership. This already permits ordinary passenger users to request driver registration at the policy layer. Frontend role gate is the known application blocker. Keep admin exclusion and pending/unavailable defaults.

### Profile access
- Own profile SELECT/UPDATE remains owner-scoped.
- Admin profile SELECT requires MFA (AAL2).
- Profile role changes are blocked by two triggers; role cannot be changed through the profile editor or ordinary updates.
- Do not remove or weaken either trigger to implement workspace switching.

### Driver access
- Driver SELECT allows own row; admin view requires MFA.
- Driver UPDATE allows own row/admin, with a separate MFA policy for admins.
- Driver status and sensitive-field triggers protect approval, identity and availability fields. Preserve both; they intentionally overlap.

## Booking visibility helper

Private helper `private.timovo_can_view_booking(uuid)` allows:
- booking owner;
- assigned driver;
- MFA-authenticated admin;
- eligible dispatch-ready driver viewing a pending booking in the active dispatch window and own operating city.

Dispatch eligibility includes approved driver, current licence, approved vehicle with current documents, active service city, vehicle arrangement, availability and matching operating area. This is not an exclusive-role check and appears compatible with a dual-workspace model. Preserve all conditions.

## Driver-offer visibility helper

Private helper `private.timovo_can_view_driver_offer(uuid)` allows:
- offer's driver;
- booking's passenger owner;
- MFA-authenticated admin.

It does not reject a user merely for having a driver row. This is already compatible with dual workspace. Preserve booking/offer joins and admin MFA.

## Booking validation and integrity triggers

- `validate_new_booking()` ensures authenticated caller creates only their own booking, city is active, customer offer is valid, schedule is within bounds, and forces new booking to pending/unassigned. It does not require a customer role. Preserve.
- `guard_booking_verified_documents()` prevents acceptance unless the assigned driver has a current licence and the exact assigned vehicle belongs to that driver, is approved, and has current documents. Preserve.
- `timovo_protect_accepted_booking_assignment()`, `protect_booking_records()`, location cleanup, pickup-code, notification and journey-scope triggers were enumerated. They must remain in place; fetch full definitions only if a future change touches their behavior.

## Profile and driver trigger protections

- `protect_profile_role()` rejects any role change.
- `protect_profile_system_fields()` separately protects role and creation metadata during authenticated updates.
- `protect_driver_sensitive_fields()` protects driver ID, verification status, creation timestamp and availability; admin-only changes remain protected.
- `protect_driver_status()` independently requires admin approval for verification changes and prevents unapproved drivers from changing availability.
- Do not remove or weaken these protections to achieve workspace switching.

## Important architectural conclusion

The database already has a clean basis for separate capabilities:
- passenger capability can be inferred from a non-admin authenticated identity and booking ownership;
- driver capability comes from an own driver record plus existing approval/eligibility rules;
- administrator capability comes only from `admin_users` with MFA where required.

The app's exclusive `window.timovoAccountRole` is the main presentation conflict. Keep `profiles.role` unchanged for now. Do not add a role migration or loosen the profile CHECK constraint just to support two workspaces.

## Remaining blockers before implementation

1. Inspect all frontend uses of `window.timovoAccountRole` and classify them as navigation, passenger capability, driver capability or admin gate.
2. Inspect the complete driver application submit path and account refresh flow before patching.
3. Review passenger RPCs already identified in `DUAL_WORKSPACE_RPC_REVIEW.md` and make authorization-only replacements based on complete current function bodies.
4. Prepare exact policy/function SQL as a migration artifact only after a real backup/export is available. The live Supabase MCP migration endpoint is an apply operation, not a draft editor.
5. Test all owner, admin, driver approval, MFA, payment, location and dispatch cases before applying to live data.

No production database migration, branch merge or deploy was performed.
