# TIMOVO service_role server-side caller inventory and future-table ACL review

Date: 2026-12-09  
Project: `xgtqeoeuxlvqwyqyolki`  
Scope: read-only review of deployed Edge Functions and current table privileges  
Status: **No database or function changes made**

## Executive result

The live Supabase project currently lists exactly two active Edge Functions:

1. `trip-payment-checkout` — JWT verification enabled.
2. `paystack-webhook` — JWT verification disabled, as expected for a provider webhook that performs its own signature verification.

Both functions create a Supabase client using `SUPABASE_SERVICE_ROLE_KEY`. No other active Edge Function was returned by the current project listing. This is an inventory of the deployed Edge Functions only; it does not prove there are no external scripts, admin tools, scheduled jobs, or other clients using a service-role key.

## Deployed caller map

### trip-payment-checkout (active, version 3, verify_jwt=true)

Authentication:
- Reads the bearer token from the incoming request.
- Creates a user-scoped client with the anon key and bearer token.
- Calls `auth.getUser(token)` to validate the session and obtain the user ID and email.
- Uses the service-role client only after validating the user session.

Service-role database operations observed:
- `bookings`: SELECT booking ID, customer ID, status, agreed fare, currency, and driver ID; then verifies booking customer ID equals the authenticated user ID.
- `trip_payment_attempts`: SELECT pending attempt; INSERT a new pending attempt; UPDATE an expired pending attempt to failed; UPDATE a failed provider initialization; UPDATE checkout URL after successful initialization.

External provider operation:
- Calls Paystack transaction initialization with the server-side secret key.
- Sends an idempotency key to Paystack.
- Stores payment attempt state in the database.

Important boundary:
- This function's booking ownership check is application logic performed before service-role access. Service-role access bypasses RLS; it is not a substitute for that ownership check. Future edits must preserve the identity check and test cross-user booking IDs.

### paystack-webhook (active, version 2, verify_jwt=false)

Authentication:
- Does not rely on a user JWT.
- Validates the provider webhook signature against the raw request body.
- Supports timestamped Paystack-Signature with a five-minute timestamp window and a legacy signature fallback.
- Verifies the transaction with Paystack before marking the local attempt as paid.

Service-role database operations observed:
- `trip_payment_attempts`: SELECT payment attempt by provider and provider reference.
- UPDATE the matching attempt from pending to succeeded, guarded by attempt ID and pending status.

Important boundary:
- Do not enable JWT verification unless the webhook authentication design is changed deliberately.
- Do not remove raw-body signature verification, timestamp validation, Paystack transaction verification, amount/currency/reference comparisons, or the conditional pending-status update.

## Current service_role privileges on observed tables

Read-only privilege checks returned:

| Table | SELECT | INSERT | UPDATE | DELETE | TRUNCATE |
|---|---:|---:|---:|---:|---:|
| bookings | Yes | Yes | Yes | Yes | Yes |
| trip_payment_attempts | Yes | Yes | Yes | Yes | Yes |

The two Edge Functions' observed code paths require:
- `bookings`: SELECT only.
- `trip_payment_attempts`: SELECT, INSERT, UPDATE.
They do not show direct DELETE or TRUNCATE operations.

This does not justify revoking existing table privileges immediately. Other callers, administrative operations, triggers, or operational recovery scripts may rely on them. Existing-table narrowing is a separate proposal requiring a complete caller inventory and regression tests.

## Future-table default ACL recommendation

A staged proposal can remove automatic default table privileges from `service_role` for tables created by `postgres` in `public`, while preserving explicit grants on existing tables:

```sql
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM service_role;
```

If adopted, future server-side functions must receive explicit minimum grants per table. For example, if a future Edge Function needs to read and update a new payment-related table, its migration must explicitly grant only SELECT and UPDATE to service_role after table creation. Do not grant all privileges by habit.

This is not yet an executable migration. It must be tested in an isolated restored environment first, with the migration owner confirmed as `postgres`.

## What is not yet proven

- Whether Cloudflare Workers, scripts, local admin tools, or other external services use a service-role key.
- Whether any scheduled or third-party job writes directly to Supabase.
- Whether the service-role key is configured in any additional environment.
- Whether future tables will be accessed by Edge Functions or operational tooling.
- Whether current service_role DELETE/TRUNCATE privileges are relied upon by any uninspected process.

Therefore the recommendation is to narrow defaults for newly created tables only after isolated testing, not to revoke broad privileges on existing tables now.

## Required tests before adoption

- [ ] Verify the migration runner role creates the new test table as `postgres`.
- [ ] Capture service_role default table privileges before the test.
- [ ] Apply the service_role default revoke in an isolated environment.
- [ ] Create a fresh table and verify service_role receives no automatic table privileges.
- [ ] Explicitly grant only the required test operations and verify them.
- [ ] Exercise an Edge Function test harness against a disposable table using a server-only service key.
- [ ] Confirm existing bookings and payment flows are unaffected by the future-object-only change.
- [ ] Confirm existing table ACLs do not change.
- [ ] Test rollback by restoring the observed previous default privileges in the isolated environment.
- [ ] Audit any Cloudflare Workers, admin scripts, scheduled jobs, and external service integrations before release.

## Change record

Read-only operations only:
- Listed deployed Edge Functions.
- Retrieved source for both deployed functions.
- Queried current service_role privileges for `bookings` and `trip_payment_attempts`.

No SQL writes, migration execution, function deployment, secret access, Auth changes, Storage changes, branch creation, paid resource creation, or production configuration changes occurred.

## Related review documents

- [Postgres future-table default privilege proposal](./TIMOVO-POSTGRES-FUTURE-TABLE-DEFAULT-PRIVILEGE-PROPOSAL-REVIEW-ONLY-2026-12-09.sql)
- [Default ACL isolated test and release checklist](./TIMOVO-DEFAULT-ACL-ISOLATED-TEST-AND-RELEASE-CHECKLIST-2026-12-09.md)
- [Authenticated table grant narrowing review](./TIMOVO-AUTHENTICATED-TABLE-GRANT-NARROWING-REVIEW-AND-SQL-PACKAGE-2026-12-09.md)
