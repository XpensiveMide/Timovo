# TIMOVO — notifications, support communication and incident-alert delivery audit

**Date:** 7 December 2026  
**Scope:** Read-only review of live notification schema, RLS, notification-producing database triggers, notification UI, Realtime subscription wiring, and safety-report messaging.  
**Status:** Audit only. No notifications, reports, users, trips, database records, deployment or production settings were changed.

## Executive decision

**NO-GO for public launch with any promise of immediate support, push alerts, SMS, email or emergency monitoring.**

TIMOVO has a working in-app notification record system. Database triggers create notification rows for driver offers, booking status changes, trip messages, document reviews, ratings and safety reports. The frontend reads the latest 30 notifications, shows an unread count, allows the user to mark their own notifications as read, and subscribes to notification-table Realtime changes.

However, this is **in-app notification delivery only** based on the inspected implementation. No push subscription/device-token registration, push provider, SMS provider, transactional email provider, or staffed alert acknowledgement workflow was found. A notification row being inserted does not prove that a user sees it promptly, that a phone receives an alert while the app is closed, or that an administrator has read and acted on a safety report.

## 1. What currently creates notifications

Live database triggers/functions inspected:

- New driver offer → notification to the customer with the offered fare.
- Booking status changes → notification to customer and assigned driver for accepted, arrived, in-progress, completed and cancelled states.
- New trip message → notification to the other assigned trip participant.
- Driver verification document review → notification to the driver.
- Trip review submitted → notification to the person being rated.
- New trip safety report → receipt notification to the reporter and an alert row for every current admin user.

These are database inserts. They do not themselves send an operating-system push alert, SMS, email or phone call.

The safety-report trigger's message says: “Our team will review it.” The user interface also says the team has been notified. The inspected system has no verified alert delivery or acknowledgement, on-call roster, response-time target, staffed support operation or escalation path. This wording overpromises what the technical system proves.

## 2. Notification table and access

The live `notifications` table stores:
- recipient user ID;
- optional booking ID;
- notification type, title and body;
- read timestamp and creation timestamp.

RLS policies inspected:
- authenticated users can read only their own notifications;
- authenticated users can update only their own notification rows.

The table also has authenticated table-level INSERT, DELETE and TRUNCATE grants in addition to SELECT/UPDATE. The inspected RLS policies do not provide authenticated INSERT/DELETE row policies, but TRUNCATE is a table-level privilege that is not constrained by row-level security. No destructive test was performed. Remove unnecessary table privileges after staging verification, especially TRUNCATE, and preserve server-side insertion through trusted database functions.

## 3. Frontend delivery and refresh

The notification panel:
- loads the most recent 30 rows for the signed-in user;
- calculates unread count from those rows;
- displays title, body and local timestamp;
- allows marking an unread row as read;
- reloads the list after a successful read update.

The account refresh flow subscribes to Postgres Changes on the notifications table filtered by the signed-in user's ID. On an event, it reloads notifications. The app also subscribes to booking changes and refreshes booking/driver views.

**Limitations:** the notification list is limited to 30 items; no pagination/archive UI was found. The app relies on the browser being open and its Realtime connection being active. The inspected UI does not establish push delivery when the app is backgrounded, closed, disconnected or the phone is offline. No durable retry/delivery receipt or read acknowledgement beyond the user's in-app `read_at` field was found.

## 4. Safety-report communication is not a staffed response service

The report RPC validates that the caller is a trip participant and creates a report. The trigger writes a receipt notification to the reporter and an alert notification to registered admins.

The current UI tells the reporter that the safety team has been notified and the database message says the team will review the report. The inspected implementation does not prove:
- that any admin is currently on duty;
- that the alert reaches an admin outside the open app;
- that an admin has acknowledged the report;
- that the report is triaged within a stated time;
- that an urgent report triggers a phone call or emergency response;
- that an unresolved report escalates to another person.

The emergency dialler link correctly states that TIMOVO does not contact emergency services or dispatch responders and directs users in immediate danger to call 112. Preserve that truthful limitation until a real, tested response operation exists.

## 5. Customer and driver support contact

The inspected main frontend contains a phone link for calling the assigned driver and an emergency 112 dialler link. No verified customer-support phone number, support email address, in-app support ticket workflow, live staffed chat, or support case acknowledgement process was found in the inspected `index.html`.

Do not publish invented contact details or describe the admin notification inbox as live support. Before public launch, establish a real contact route that the operator can answer, define operating hours and escalation expectations, and show those limits clearly in the app.

## 6. Data inventory observation

The live notifications table contained **zero rows at the time of this read-only check**. This is only a point-in-time observation and does not prove that triggers are not working; it means there were no notification records available to inspect for real-world delivery outcomes. No test notification was inserted and no user was contacted.

## 7. Required P0 release work

1. Remove unnecessary authenticated notification-table privileges, especially TRUNCATE, after testing the exact least-privilege grants in staging.
2. Implement a durable delivery layer with provider receipts, retries, deduplication and delivery status. Keep in-app notifications as the source of truth.
3. Add opt-in device registration and secure token lifecycle if push notifications are introduced; support revocation and stale-token cleanup.
4. Establish verified SMS/email providers only if needed and only after cost, consent, privacy and abuse controls are understood. Do not assume these are free.
5. Build an operator support inbox with assignment, acknowledgement, severity, timestamps, escalation and append-only action history.
6. Replace “our team has been notified / will review” with truthful wording until alert delivery and staffed coverage are operational and tested.
7. Add urgent safety triage separate from ordinary service feedback, with clear 112 guidance and no false claim that TIMOVO dispatches emergency responders.
8. Add notification pagination, retention policy, duplicate suppression and tests for offline/reconnect/background behavior.
9. Test in staging: offer, arrival, trip start, completion, cancellation, chat message, document review, rating and safety report; verify correct recipient, no cross-account disclosure, retry behavior and actual device delivery.
10. Run real iOS Safari and Android Chrome tests with the app foregrounded, backgrounded, closed and offline.

## Release decision

**NO-GO for public launch as a fully supported or push-enabled ride service.** Database-backed in-app notifications and Realtime refresh exist, but external alert delivery, reliable background notification, customer support contact and staffed safety-report response have not been established.

No production writes, test messages, notifications, safety reports, emails, SMS, push alerts, configuration changes or deployments were performed.
