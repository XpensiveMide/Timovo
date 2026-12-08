# TIMOVO passenger/driver experience and vehicle-identification UI audit

**Date:** 8 December 2026  
**Branch:** `feature/timovo-live-trip-map`  
**Source inspected:** `index.html` at feature branch commit containing blob `b7e0b665fb33aa44dee80afb46208d005f4d6a39`.  
**Scope:** Read-only inspection of passenger booking cards, assigned-driver identity renderer, driver vehicle form, active-trip cards, fare-offer screen and shared safety-report UI.  
**Production safety:** No application code, database records, Storage objects, settings or deployments were changed.

## 1. Passenger experience — what is present

- Passenger booking form captures pickup, destination, state/city, requested vehicle/service type and phone.
- The customer does not submit a fare offer; drivers submit fare offers and the passenger can accept a pending offer.
- Passenger booking card shows trip status and, for active assigned trips, offers driver identity details, optional live location/map, trip chat, emergency assistance and safety reporting.
- Assigned-driver renderer displays verification status, driver name, vehicle make, model, type and plate number. Driver phone is also displayed as a direct call link when returned by the RPC.
- If no location has been shared, the passenger sees a message explaining that live location appears when the driver chooses to share it.
- The UI labels location older than 30 seconds as potentially delayed, but the previous GPS audit found that age is calculated at render time and is not continuously refreshed.

## 2. Vehicle identity — important gaps against the requested experience

The current driver vehicle-registration form asks for:
- Vehicle type
- Make
- Model
- Plate number

It does **not** collect vehicle colour. The passenger identity card does **not** display colour. It also does not display a vehicle photo, VIN/chassis identifier or a booking-specific vehicle approval status.

The passenger renderer calls `customer_get_assigned_driver_details` and displays fields returned by that RPC. Earlier database/RPC review found that the function selects the driver's latest vehicle rather than a vehicle ID immutably bound to the accepted offer/booking. Consequently, the UI cannot guarantee that the displayed vehicle is the exact vehicle the driver used when the offer was accepted if their vehicle records change.

**Assessment:** Partial implementation only. The UI shows useful identity details, but it does not yet meet the requested complete, reliable vehicle-identification standard. Colour collection/display and an approved vehicle ID plus immutable booking snapshot are required before claiming exact vehicle identity is guaranteed.

## 3. Driver experience — what is present

- Driver dashboard shows pending booking requests in the driver's operating area.
- Driver sets their own fare and sends it to the passenger.
- Active-trip card shows route, trip status and passenger counterpart profile.
- Driver can optionally share live location with the passenger, cancel before trip start under the available states, advance trip status and complete the trip.
- Emergency assistance and the shared safety-report form appear on active-trip cards.

The active-trip card does not show a prominent passenger/driver mutual conduct standard or an explicit acknowledgement that passengers must treat drivers respectfully and must not threaten, harass, abuse or use violence against them.

## 4. Respect, conduct and reporting

The shared safety-report UI is available on passenger active-trip cards and driver active-trip cards. It includes categories for unsafe driving, harassment/threatening behaviour, identity mismatch, vehicle condition, payment dispute, property damage and other trip-related issues. It directs people in immediate danger to call 112.

Gaps:
- No dedicated category explicitly names passenger abuse, threats or violence against a driver.
- No dedicated category explicitly names driver abuse, threats or violence against a passenger.
- No visible mutual conduct code or clear respectful-treatment requirement in the inspected passenger/driver active-trip screens.
- No in-screen explanation of how a complaint is acknowledged, reviewed, appealed or protected from retaliation.
- Existing backend review previously found no complete appeals workflow or append-only review history. A submitted report creates an in-app notification row; actual human acknowledgement/response is not proven.

**Assessment:** A basic shared report channel exists, but it is not yet a complete driver-protection or passenger-protection programme. Do not imply that TIMOVO has a staffed emergency response service or guaranteed human monitoring.

## 5. Prioritised product requirements

### P0 — before public dispatch
1. Add vehicle colour to driver registration and validation.
2. Bind one approved vehicle ID to the driver offer/acceptance and booking; snapshot make, model, type, colour and plate on the booking.
3. Display the booking snapshot prominently to the passenger immediately after driver assignment and before pickup, even when live GPS is unavailable.
4. Prevent vehicle identity edits/substitution during an active trip; require passenger-visible reassignment consent if a legitimate replacement is ever allowed.
5. Add a clear, balanced mutual conduct policy: respectful treatment is mandatory; abuse, harassment, threats, discrimination, intimidation and violence are prohibited.
6. Make driver safety reporting explicitly include passenger abuse/threats/violence, and passenger reporting explicitly include driver abuse/threats/violence.
7. Define a real complaint acknowledgement, review, evidence-retention, fair restriction and appeal process before promising enforcement.

### P1 — before wider rollout
1. Add an optional verified vehicle photo and a safe way for passengers to confirm plate/colour/type without relying on GPS.
2. Add accessible, plain-language conduct reminders before a trip begins.
3. Show complaint reference, next steps and realistic response expectations; distinguish an in-app notification from a human-reviewed emergency service.
4. Test the complete experience on iPhone Safari and Android Chrome, including small screens and poor connectivity.

## 6. Release decision

**NO-GO for public dispatch remains unchanged.** The current interface has a useful foundation, but vehicle identity is incomplete and not guaranteed to be bound to the accepted booking. The conduct/reporting experience also needs explicit mutual protection and a real review/appeal process.

No production changes were made. This document is an audit and requirements record only.
