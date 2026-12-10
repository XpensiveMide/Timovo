# TIMOVO Passenger and Driver Booking Authorization Review — 2026-12-09

## Scope and safety
Read-only review of Supabase RLS policies, booking/offer triggers, and selected SECURITY DEFINER RPC definitions. No bookings were created, cancelled, or updated. No schema changes, user changes, deployments, or production writes were made.

## Protections found

### Booking ownership and trip state
- The bookings table has RLS enabled. Authenticated users can insert only their own pending, unassigned bookings.
- Booking SELECT access is limited to the customer, assigned driver, or an approved/available driver operating in the matching active service city while the booking is pending.
- There are no direct client UPDATE or DELETE policies for bookings in the inspected policy set.
- A trigger blocks authenticated direct booking updates/deletes unless the expected internal transaction setting is set; the intended path is authorized TIMOVO RPCs.
- Customer cancellation RPCs check that the booking belongs to the caller and that its status is eligible for that cancellation path.
- Driver cancellation checks that the booking is assigned to the caller and is still pre-trip.
- Driver trip-status updates check assigned driver identity and enforce accepted → arrived → in_progress → completed transitions.

### Driver offers
- RLS permits drivers to read their own offers and customers to read offers for their own bookings.
- Offer insertion is constrained by a trigger that checks the authenticated driver identity, minimum fare, driver approval and availability, matching operating state/city, pending booking state, and active service area.
- Offer acceptance locks and rechecks the booking, driver, and offer; it verifies customer ownership and driver approval/availability/location before assigning the driver and agreeing the fare.
- Offer notifications are generated for the customer.

### Trip counterpart data, reviews, and reports
- Counterpart profile/reputation functions check that the caller is one of the booking's participants and that the booking is in an allowed assigned/completed state.
- Review submission requires a completed trip, valid rating, and caller participation; a uniqueness constraint is used to prevent a second review for the same reviewer/booking.
- Safety report submission checks caller participation, report category, and description length.
- Review and safety-report table RLS limits visibility to the reviewer/reviewee or reporter/admin respectively.

## Important vehicle identity gap — launch blocker
The current `bookings` table has no vehicle ID/foreign key. The inspected `customer_get_assigned_driver_details` function selects the assigned driver's most recently created vehicle, rather than a vehicle selected and locked to that booking.

Consequences:
- A driver with multiple registered vehicles may have a different vehicle displayed from the one actually used for the trip.
- Updating or adding a vehicle after assignment can change what the passenger sees when the details function is called again.
- The database does not yet enforce passenger approval of the exact vehicle for that booking.
- The inspected vehicle table has type, make, model and plate number, but no vehicle colour or vehicle photo columns.

Required additive design:
1. Add a booking-bound vehicle reference, selected by the driver when making the offer or during a controlled assignment step.
2. Validate that the vehicle belongs to the assigned driver and is approved/eligible.
3. Freeze the assigned vehicle identity for the active booking, with an audited change process.
4. Return only that booking's vehicle details to its passenger.
5. Require passenger confirmation before pickup and re-confirmation after any authorized vehicle change.
6. Add verified colour and photo fields and validation; do not infer or fabricate vehicle details.
7. Test multiple-vehicle drivers, vehicle changes, concurrent offer acceptance, and passenger confirmation in an isolated environment.

## Additional issues to resolve
- The booking-location validation triggers check that the state/city pair exists and that a city is active, but the active-city check in the new-booking trigger is based on city name alone. Review this for ambiguous city names across states and make the active check match the exact state/city/country tuple.
- The driver service-area RPC accepts a listed Nigerian state/city even if that service area is inactive. Drivers are prevented from going online unless their selected service area is active, but the UI should clearly explain inactive areas and avoid presenting them as currently available.
- Drivers can update their own vehicle records under RLS. The app should prevent a vehicle change during an active assigned trip unless a controlled, audited reassignment and passenger reconfirmation process is used.
- The booking SELECT policy exposes pending booking rows to eligible local drivers. Review the exact columns returned by the client and consider a restricted dispatch view/RPC so drivers receive only the information needed to decide whether to offer, with precise pickup details disclosed only at the appropriate stage.

## Conclusion
Booking ownership and trip-state checks are meaningful safeguards in the inspected policies and RPCs. The highest-priority gap is the absence of a booking-bound vehicle assignment and passenger vehicle confirmation. Location validation and pending-booking data minimization also need attention. These are findings from static/read-only inspection, not adversarial runtime tests. No production changes were made.
