# TIMOVO Technical Reliability, Performance and Disaster Recovery Programme

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Development branch:** `feature/timovo-live-trip-map`  
**Supabase project:** `xgtqeoeuxlvqwyqyolki`  
**Status:** Read-only infrastructure review and proposed programme — not implemented  
**Scope:** Nigeria-first pilot, with architecture designed for global growth  
**Change boundary:** Documentation only. No backup, restore, migration, database, account, application, hosting, environment, deployment, billing or infrastructure setting was changed.

## 1. Executive commitment

TIMOVO must not lose people's accounts, driver verification, active bookings, messages, safety reports or financial records because of a deployment mistake, database failure, provider outage, network interruption or human error.

Reliability is not a slogan or a green status badge. It is demonstrated by:
- Measured service health.
- Predictable failure behavior.
- Safe retries and duplicate protection.
- Independent backups.
- Proven restoration.
- Documented recovery ownership.
- Capacity testing before growth.
- Clear communication when service is degraded.

**Principle:** preserve data first, keep safety-critical information accurate, degrade gracefully, restore in a controlled order and never claim recovery capability that has not been tested.

## 2. Current infrastructure facts verified

### 2.1 Supabase
The current Supabase project is:
- Project name: Timovo.
- Project reference: `xgtqeoeuxlvqwyqyolki`.
- Region: `eu-west-1`.
- Database engine: PostgreSQL 17.
- Project status at review: `ACTIVE_HEALTHY`.
- Project creation timestamp returned by the platform: 22 November 2026.

The platform returned a migration history inventory. This is useful evidence that migration records exist in the database. It does **not** prove that the original SQL source for every applied migration is preserved in Git, that the migration sequence can be replayed from an empty database, or that a backup can be restored.

No Supabase development branches were returned by the branch inventory at review time.

### 2.2 Migration source and recovery gap
Prior repository review found that original SQL source files for the applied migration history were not recovered into the repository. The current migration ledger is accessible, but the original migration files must be preserved and reconciled with the live schema before relying on migrations for disaster recovery.

Never reconstruct a migration file from its name alone. A migration name is not a schema backup.

### 2.3 Backup and restore evidence
The available read-only project inspection did not establish:
- A recent complete database backup artifact.
- An independent Storage-object archive.
- A checksum/manifest for backup contents.
- A documented backup retention schedule.
- A successful isolated restore.
- A measured recovery point objective (RPO).
- A measured recovery time objective (RTO).

This means recovery is **not yet proven** in this review. It does not mean the provider has no managed backups; provider backup features and account-level settings require separate verification.

### 2.4 Existing database architecture
The project contains a real booking/dispatch database workflow, including:
- Bookings and lifecycle transitions.
- Driver offers and offer acceptance.
- Driver availability and service areas.
- Driver identity documents and review states.
- Notifications and trip messages.
- Trip location records.
- Safety reports and trip reviews.
- Payment-attempt foundation with provider reference and idempotency fields.

Database constraints, triggers, RPCs and RLS policies provide useful server-side enforcement. Realtime is enabled for booking/offer updates in the recorded migration history. Realtime delivery must still be treated as an acceleration mechanism, not the only source of truth.

### 2.5 Platform advisor findings at review
The current Supabase issue inventory reported:
- Leaked/compromised-password protection disabled (security warning).
- 17 SECURITY DEFINER functions executable by authenticated users (warning; not proof of exploit; each function's internal authorization and intended caller access must be reviewed).
- One unindexed foreign key on `trip_payment_attempts.payer_id` (performance information).
- 16 unused-index notices (information; not proof those indexes should be removed).
- Four multiple-permissive-policy notices (performance warning).
- No health issues returned by that advisor inventory at the time of review.

Unused-index notices must not trigger automatic deletion. Low-traffic pilot indexes may not yet have usage; removing an index can damage future performance or constraint enforcement. Analyze query plans and workload before any index change.

## 3. Reliability objectives

The following are proposed pilot design targets, not measured current performance or public service promises.

| Area | Proposed target | Measurement |
|---|---|---|
| Booking API availability | 99.5% monthly during staffed pilot | Successful server-side booking operations / eligible requests |
| Authentication availability | 99.5% monthly | Successful auth service health and synthetic sign-in |
| Booking integrity | No duplicate accepted assignment for one booking | Database invariant tests |
| Payment integrity | No duplicate ledger movement for a provider event | Idempotency and reconciliation tests |
| Active-trip state | No silent loss of authoritative lifecycle state | Database audit and synthetic checks |
| Recovery point objective | Target 15 minutes for critical transactional data once backup method supports it | Backup timestamps and restore verification |
| Recovery time objective | Target 4 hours for core booking service once tested | Timed disaster-recovery exercise |
| Critical incident acknowledgement | Per OCC staffing plan; no 24/7 claim until staffed | Human acknowledgement record |
| Data restoration | 100% of sampled critical records reconcile after test restore | Checksums, counts and referential checks |

Do not advertise these targets until instrumentation and repeated tests prove they are achievable. If budget or plan limits cannot support a target, publish a realistic lower target and design accordingly.

## 4. Service dependency map

Document every dependency, owner, failure mode and fallback:

1. Passenger/driver device and mobile browser.
2. DNS and TLS.
3. Cloudflare Pages/static frontend delivery.
4. Supabase Auth.
5. Supabase Postgres database.
6. Supabase Realtime.
7. Supabase Storage.
8. Email confirmation and password-reset delivery.
9. SMS/OTP provider if introduced.
10. Map tiles/geocoding provider.
11. Payment provider when enabled.
12. Push-notification provider if introduced.
13. Support/Operations Command Centre.
14. External emergency services and local response partners.

A green frontend page does not mean Auth, database, Realtime, Storage or payments are healthy. Monitor each separately.

Maintain a dependency register with:
- Service and purpose.
- Provider and region.
- Criticality.
- Data disclosed.
- Authentication/secret owner.
- Rate and plan limits.
- Status/incident page.
- Support escalation route.
- Recovery/fallback.
- Contract and renewal dates.

## 5. Backup strategy: three independent layers

### 5.1 Layer A — provider-managed recovery
Verify in the actual Supabase project and plan:
- What managed backup mechanism is included.
- Backup frequency and retention.
- Whether point-in-time recovery is available on the current plan.
- Whether backups include database schema and data.
- Whether Storage objects are included or require separate export.
- Whether Auth data and relevant configuration are covered.
- How restoration is initiated and whether it overwrites the live project.
- Expected restore duration and any billing implications.

Do not infer availability from generic product documentation or project health. Record the actual plan, feature setting, last backup timestamp and retention.

### 5.2 Layer B — independent database export
Create an encrypted, independently stored export using a trusted workstation and supported Supabase/Postgres tooling:
- Database schema and data.
- Roles/grants/policies/functions/triggers/extensions as supported.
- Auth-related records only through approved supported backup processes.
- Migration history and source files.
- Critical configuration inventory, excluding secret values from the repository.

Do not use unsafe SQL filesystem functions or attempt to extract provider server files through SQL.

### 5.3 Layer C — independent Storage archive
Database backups do not automatically prove that uploaded files are recoverable.

Archive:
- Driver verification documents.
- Profile photos.
- Future listing or trip evidence files.
- Object keys and metadata.
- Bucket definitions and policies.
- Checksums and object counts.

Encrypt archives, restrict access, and store them separately from the primary project. Test restoration of representative files and confirm that database references still resolve.

### 5.4 Backup security
- Encrypt backups at rest and in transit.
- Keep encryption keys separate from backup storage.
- Restrict access to named custodians.
- Require MFA for backup administration.
- Log backup downloads and restores.
- Never commit secrets, service-role keys, database passwords or raw personal data to GitHub.
- Use immutable or versioned backup storage where available and affordable.
- Test restoration without exposing real user data to unnecessary people.
- Define secure deletion and retention.

## 6. Recovery objectives and retention

Proposed backup schedule, subject to provider plan, storage cost and operational capacity:

| Asset | Proposed cadence | Retention starting point |
|---|---|---|
| Critical database | Daily full plus provider-supported point-in-time recovery where available | 30 daily / 12 monthly encrypted copies |
| Migration source | Every change in Git; tagged release snapshots | Indefinite source history |
| Storage objects | Daily incremental or changed-object archive | 30 daily / 12 monthly, subject to legal retention |
| Infrastructure/config inventory | Every change and before release | Current plus prior 12 versions |
| Secrets | Managed secret store with controlled rotation; never Git backup | Per provider/security policy |
| Recovery evidence | Every exercise and production incident | Operational/legal schedule |

These are proposed targets, not current backup settings. Minimize personal data retained in backup archives and define deletion propagation when retention expires.

## 7. Restoration procedure

Restoration must be tested in an isolated environment first.

### 7.1 Declare and classify
- Incident commander is named.
- Determine whether issue is application, database, storage, auth, provider, network, security or data corruption.
- Stop unsafe writes or risky releases if needed.
- Preserve logs and incident evidence.
- Communicate known impact without speculation.

### 7.2 Select recovery point
- Identify the last known-good backup and its timestamp.
- Compare expected data loss against RPO.
- Confirm whether provider point-in-time recovery or independent export is appropriate.
- Obtain required approvals before any production restore.
- Record the decision and approver.

### 7.3 Restore into isolation
- Create or use a non-production recovery environment.
- Restore database.
- Restore Storage objects and metadata.
- Apply only verified migration source in correct order if required.
- Restore required Auth/configuration through supported mechanisms.
- Keep external integrations disabled or in test mode.

### 7.4 Validate
- Schema and migration version match expected state.
- Referential integrity checks pass.
- Account/profile counts reconcile.
- Booking and assignment counts reconcile.
- Verification records and private document references reconcile.
- Message, notification and safety-report references reconcile.
- Payment attempts and ledger records reconcile.
- Storage object counts/checksums match.
- RLS and grants are correct.
- Auth redirect URLs and email flows work in test.
- Realtime subscriptions recover.
- Synthetic passenger and driver journeys pass.

### 7.5 Approve production recovery
Production restoration requires explicit human approval, impact assessment, maintenance communication, rollback plan and verified backup of the current state. Never run a restore casually; it may overwrite newer production data.

### 7.6 Post-restore
- Monitor errors and latency.
- Reconcile transactions created near the incident.
- Notify affected users where required.
- Rotate secrets if exposure is suspected.
- Record data loss window and corrective actions.
- Schedule a follow-up exercise.

## 8. Migration and schema-change governance

The migration ledger is useful but source provenance must be recovered.

Required process:
1. Preserve every original migration SQL file in Git.
2. Compare source migration history to the database's applied migration ledger.
3. Identify missing, duplicate, reordered or manually applied changes.
4. Record current schema snapshot as a reference—not as a substitute for source history.
5. Build a clean disposable database and replay migrations in order.
6. Validate schema, functions, policies, triggers, indexes and constraints.
7. Run application tests against that disposable database.
8. Review migration for lock duration, table rewrite, backfill and rollback impact.
9. Back up before production migration.
10. Apply through reviewed deployment workflow.
11. Verify post-migration health and application journeys.

Never:
- Reconstruct missing migration SQL from migration names.
- Edit an already-applied migration and assume production changes.
- Run destructive DDL in production without backup and tested rollback/recovery.
- Use the production database as the only test environment.
- Merge schema migrations without checking branch drift.
- Delete apparently unused indexes based only on advisor warnings.

## 9. Application deployment reliability

### 9.1 Branch separation
- Continue development on `feature/timovo-live-trip-map`.
- Keep `main` as production.
- Never commit experimental code directly to production.
- Require reviewed pull request and CI checks before merge.
- Verify exact deployed commit and build result.
- Keep a known-good release reference and rollback instructions.

### 9.2 Build and release gates
- Syntax/build checks.
- Static security scan.
- Dependency vulnerability review.
- Database migration compatibility check.
- Auth redirect and environment configuration check.
- Synthetic passenger/driver journeys.
- Booking concurrency and idempotency tests.
- Mobile viewport and low-bandwidth checks.
- No secret or private data in frontend bundle.
- Deployment preview smoke tests.
- Explicit release approval.

### 9.3 Rollback
- Preserve previous known-good frontend artifact.
- Roll back frontend independently where compatible.
- Do not automatically roll back a database migration if it is not backward-compatible.
- Prefer expand-and-contract migrations: add compatible structure, deploy compatible code, backfill, switch usage, then remove old structure only after verification.
- Document data migrations separately from code rollback.
- Test rollback before release for high-impact changes.

## 10. Performance and capacity engineering

### 10.1 Booking and dispatch
- Keep booking state transitions server-authoritative.
- Use transactional locking/constraints for offer acceptance and driver assignment.
- Ensure idempotency for retries and network timeouts.
- Avoid unbounded client polling.
- Use Realtime for prompt updates, but re-fetch authoritative state after reconnect.
- Bound list queries with pagination and sensible filters.
- Avoid repeated full-table reads.
- Measure query plans on realistic synthetic data.

### 10.2 Database
Monitor:
- CPU, memory and connection pressure.
- Active/idle connections and pool saturation.
- Slow queries and query frequency.
- Lock waits and deadlocks.
- Table/index growth.
- Vacuum/analyze health and bloat.
- Replication/Realtime lag where available.
- Storage and backup growth.
- Error rates and connection resets.

Index decisions:
- Add indexes to measured high-value query paths.
- Check foreign-key indexes.
- Use EXPLAIN/EXPLAIN ANALYZE on safe representative queries.
- Consider write amplification and storage cost.
- Never drop an index solely because a low-traffic pilot has not used it.

### 10.3 Frontend
- Keep initial page payload small.
- Defer nonessential assets.
- Compress and appropriately size images.
- Avoid loading heavy map resources before needed.
- Cache static assets safely.
- Do not cache private trip, profile or payment responses in shared/public caches.
- Show clear loading, retry and offline states.
- Preserve form input locally only where safe and avoid persisting sensitive data.

### 10.4 Realtime and notifications
- Reconnect with bounded exponential backoff and jitter.
- Re-fetch authoritative booking state after reconnect.
- Prevent duplicate event handling.
- Show whether an update is live, delayed or unavailable.
- Do not treat a queued notification as proof of delivery or human acknowledgement.
- Keep database state correct even if Realtime or email is down.

## 11. Low-network and offline resilience

TIMOVO will operate in areas where connectivity can be inconsistent.

Passenger experience:
- Show connection status.
- Preserve unsent non-sensitive booking form values during transient failure.
- Never show a booking as confirmed until the server confirms it.
- Use an idempotency key for safe retry.
- Warn when fare/driver availability may be stale.
- Provide a safe manual support path when online booking fails.

Driver experience:
- Show availability sync state.
- Do not claim online/available when the server has not confirmed the state.
- Queue only safe, non-authoritative user actions.
- Do not allow an offline client to invent trip completion, payment or assignment.
- Reconcile after reconnect and surface conflicts for human review.

Critical safety:
- Show last-known location timestamp and uncertainty.
- Do not show stale coordinates as live.
- Provide local emergency contact information only after jurisdictional verification.
- Do not claim that emergency dispatch or a human operator was contacted unless that is confirmed.
- Provide a non-app fallback where data connectivity fails.

## 12. Graceful degradation and failure modes

| Failure | Expected behavior |
|---|---|
| Map provider down | Booking and trip state still work; show text directions/landmarks and map-unavailable notice |
| Realtime down | Fall back to bounded polling/manual refresh; authoritative state remains in DB |
| Email delivery delayed | Show pending confirmation and safe resend; do not create duplicate accounts |
| Storage unavailable | Preserve existing records; pause document submission and explain retry |
| Auth provider degraded | Do not bypass authentication; explain sign-in issue and preserve safe non-sensitive form state |
| Database unavailable | Disable state-changing actions; never simulate success |
| Payment provider down | Do not claim paid; preserve pending state and offer safe retry/status check |
| Driver GPS denied | Show unavailable; do not fabricate location or penalize automatically |
| Network lost mid-booking | Query booking by idempotency key before retrying |
| Notification failure | Persist authoritative event and retry delivery; show in-app status when available |

## 13. Observability and service-level monitoring

Create a service dashboard with:
- Passenger and driver sign-in success/failure.
- Booking creation latency and failure rate.
- Driver offer submission/acceptance latency.
- Booking state transition errors.
- Realtime connection and reconnect rate.
- Location update freshness distribution.
- Message send/read availability.
- Storage upload failures.
- Payment provider and webhook status when enabled.
- Database connection and slow query indicators.
- Frontend 4xx/5xx and JavaScript error rates.
- Incident acknowledgement and recovery timeline.

Use synthetic test accounts and synthetic journeys. Do not put real passenger identities, message bodies, exact locations, identity documents, passwords, OTPs or payment secrets into monitoring labels/logs.

Alert on user impact, not every harmless internal warning. Every alert needs an owner, severity, runbook and escalation path.

## 14. Incident severity and response ownership

Align with the Operations Command Centre programme:
- P0: immediate danger or critical integrity/security event.
- P1: major outage, data corruption or widespread inability to book.
- P2: significant degraded service affecting a city or core feature.
- P3: routine defect or limited feature issue.
- P4: planned maintenance or low-priority improvement.

Proposed technical roles:
- Incident Commander.
- Technical On-call.
- Database/Recovery Owner.
- Security Lead.
- City Operations Lead.
- Passenger/Driver Communications Owner.
- Finance Owner when payments are affected.

Do not promise 24/7 response until staffed and exercised. Maintain an out-of-band contact path if the main application, email or chat is unavailable.

## 15. Load and resilience test programme

Use staging, synthetic accounts and generated data. Never load-test production without a separately approved plan.

Scenarios:
1. 10x expected pilot sign-in traffic burst.
2. Simultaneous booking creation in one city.
3. Multiple drivers submitting offers for one booking.
4. Concurrent acceptance attempts for the same booking.
5. Repeated client retry after network timeout.
6. Realtime disconnect/reconnect during active trip.
7. Slow map provider and failed tile requests.
8. Database connection pool saturation.
9. Storage upload timeout and retry.
10. Email delivery delay.
11. Payment provider timeout and duplicate webhook (before payments launch).
12. Deployment with active bookings.
13. Database restore and Storage archive restore.
14. Corrupt or missing object reference.
15. Sudden traffic increase from a new city.
16. Cloud/provider outage and manual fallback.
17. Low-end phone, older browser and poor 2G/3G-style connection simulation.

Measure p50/p95/p99 latency, error rate, queue depth, recovery time, data loss and user-visible behavior. Define pass/fail thresholds before each test.

## 16. Cost-aware scaling

The project is currently on a Free tier according to prior project context; verify current billing and quotas before planning capacity.

- Do not add paid services without a cost/benefit review and explicit budget approval.
- Monitor database, Storage, egress, email, map and log quotas.
- Set alerts before approaching limits.
- Keep a per-city unit-cost model: infrastructure cost per completed trip.
- Use caching for public static assets, not private user data.
- Avoid premature microservices and complex queues.
- Start with a modular architecture and clear service boundaries.
- Upgrade only when measured load, reliability or compliance requires it.
- Never assume free-tier limits are suitable for a public launch.

## 17. Disaster recovery exercises

Before public launch:
- Conduct a database restore to an isolated project.
- Restore a representative Storage archive.
- Reconcile user/account references, bookings and uploaded document objects.
- Replay migration sources into a clean database.
- Simulate a frontend deployment rollback.
- Simulate a Realtime outage.
- Simulate an email delivery outage.
- Simulate database unavailability and test fail-closed behavior.
- Run a command-centre incident tabletop.
- Record actual RPO/RTO and unresolved gaps.

Repeat at least quarterly during active operation and after major infrastructure changes. Exercise results must include date, participants, backup reference, test environment, start/end time, records reconciled, data loss, failures and corrective owners.

## 18. Launch readiness checklist

- [ ] Provider backup configuration and retention verified in the actual project.
- [ ] Independent encrypted database export completed.
- [ ] Independent Storage archive completed.
- [ ] Backup manifest and checksums recorded.
- [ ] Isolated restore successfully completed.
- [ ] Actual RPO and RTO measured.
- [ ] Migration source history recovered and reconciled.
- [ ] Clean database migration replay tested.
- [ ] RLS, grants, functions and triggers validated after restore.
- [ ] Auth recovery and email flows tested.
- [ ] Booking/offer concurrency tests pass.
- [ ] Realtime reconnect and state reconciliation pass.
- [ ] Location stale-state behavior tested.
- [ ] Low-network flows tested.
- [ ] Monitoring and incident ownership assigned.
- [ ] Rollback and recovery runbooks approved.
- [ ] Plan quotas and cost alerts understood.
- [ ] No unverified payment or emergency-response claims.

## 19. Immediate priority order

**P0 — Recoverability**
1. Confirm actual Supabase backup/PITR features and retention for this project.
2. Recover original migration SQL files and reconcile with the live migration ledger.
3. Produce independent encrypted database and Storage backups.
4. Restore both into an isolated environment.
5. Record measured RPO/RTO.

**P1 — Safe releases**
6. Establish clean migration replay and staging tests.
7. Add pre-release checks and release/rollback runbooks.
8. Review SECURITY DEFINER and grants alongside restore testing.
9. Validate booking idempotency and concurrent offer acceptance.

**P2 — Performance**
10. Instrument booking and dispatch latency.
11. Review the payment-attempt foreign-key index warning.
12. Analyze slow queries and unused-index notices using actual workload.
13. Test Realtime reconnect and low-network behavior.

**P3 — Scale**
14. Capacity test one city before opening more.
15. Model cost per completed trip and city expansion.
16. Introduce more advanced queues/caching only when measurements justify them.

## 20. Explicit non-implementation statement

This document records a read-only review and proposed programme:
- No backup was created or restored.
- No migration was applied, deleted or reconstructed.
- No database, schema, index, policy, grant or function was changed.
- No Supabase branch was created.
- No plan, billing or infrastructure setting was changed.
- No deployment, DNS or hosting setting was changed.
- No user or booking data was modified.
- No production load test was run.

**Final standard:** TIMOVO is not disaster-ready until it has restored its own database and files in a clean environment, reconciled critical records and measured recovery time. A healthy status indicator is useful, but a tested restore is the proof.
