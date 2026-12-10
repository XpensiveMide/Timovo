# TIMOVO Single-Administrator Authorization Audit — 2026-12-09

## Scope and safety
Read-only inspection of the existing Supabase production database and the TIMOVO feature-branch administrator UI. No SQL writes, schema changes, user changes, deployments, or production application changes were made.

## Findings

### Administrator membership table
- `public.admin_users` contains exactly one row at the time of inspection and one distinct `user_id`.
- The table has `user_id uuid NOT NULL` as its primary key, referencing `auth.users(id)` with `ON DELETE CASCADE`.
- Authenticated users have SELECT only, with both existing SELECT policies restricting visibility to `user_id = auth.uid()`.
- The inspected grants show no INSERT, UPDATE, or DELETE privileges for the `authenticated` role. The `postgres` and `service_role` roles have write privileges.
- This means ordinary signed-in clients cannot directly add themselves to `admin_users` through the table's exposed privileges. Trusted service-role/backend credentials remain privileged and must never be exposed in the client.

### Privileged administrator functions
The three inspected administrator RPCs that reference `admin_users` each explicitly check that `auth.uid()` is present in `public.admin_users` before performing the privileged action:
- `admin_review_trip_safety_report`
- `admin_set_driver_verification`
- `admin_set_service_city_active`

They are SECURITY DEFINER functions, so their membership checks are especially important. The inspected definitions include those checks. This was source inspection, not live adversarial execution testing.

### Feature-branch administrator dashboard
The feature-branch UI hides the administrator dashboard by default and reveals it only after a signed-in user is found in `admin_users`. This is a usability gate, not the security boundary; database/RPC authorization must remain authoritative.

## Important limitation
The database inspection confirmed that there is currently one administrator membership row, but this audit did not disclose or compare its user ID with the owner's signed-in identity. Therefore it does **not** prove that the sole row belongs to the owner. The owner should verify that identity through a secure authenticated account check before any future administrator-membership change. No one should be added as an administrator without the owner's explicit authorization.

## Remaining checks before launch
1. Verify the existing administrator row belongs to the owner's own TIMOVO account, without exposing the UUID in public logs or documentation.
2. Inspect all grants and RPC execution privileges for every privileged/admin operation, not only the three functions listed above.
3. Test non-admin denial and owner-admin success in an isolated test environment using separate accounts.
4. Keep service-role credentials server-side and tightly controlled.
5. Complete database/Auth/Storage backup and restore verification before any production security changes.

## Conclusion
The current database has one administrator row and the inspected admin RPCs enforce membership checks. This is encouraging, but sole-owner control is not yet fully proven until the row-to-owner identity is verified and the full privileged surface is tested. No production changes were made.
