# TIMOVO booking and dispatch acceptance

This checklist is the human acceptance gate for the passenger-car pilot. It complements the disposable PostgreSQL service-area tests; it does not claim that a live dispatch, real driver, or real payment has been tested.

## Required end-to-end journey

1. Passenger signs in and creates a car-ride request in a city whose exact service mode has all eight service-area checks approved.
2. The database creates the booking as `pending` with no driver or vehicle assigned. A direct client attempt to assign a driver or change protected booking fields must be rejected.
3. Only a driver in the same operating city and state can become eligible. The driver must be approved, available, have a current licence, a currently approved car with current vehicle documents, and a fresh valid location.
4. Driver obtains a server-issued FairFare quote and submits a fare offer tied to that quote and their own approved vehicle. A stale location, expired/reused quote, invalid fare, wrong city, unavailable driver, active trip, or unapproved vehicle must fail closed.
5. Passenger reviews the offer and the assigned driver's verified status and vehicle details, then accepts. The database must lock the booking row, bind the selected driver, vehicle and exact offered fare, reject competing offers, and take the driver offline.
6. Driver marks arrival only after acceptance. Driver cannot start the trip until the passenger's six-digit pickup code is verified. Incorrect codes must count toward the configured lockout; a used code cannot be reused.
7. Driver can complete only an in-progress trip, and completion requires the explicit completion confirmation. On completion, live location and public trip-sharing tokens are cleared or revoked.
8. Passenger or driver cancellation is permitted only in the allowed pre-start states and must record who cancelled and why. Pending offers must close, the other party must be notified, and any eligible payment refund must enter the refund workflow rather than being marked successful by the client.
9. Passenger and driver see consistent booking status after refresh and on separate devices. Notifications must not expose private contact, payment, or location details to unrelated accounts.

## Negative and race tests

- Two passengers or two drivers cannot win the same booking assignment.
- A driver cannot accept a second active trip.
- A driver cannot submit an offer for another driver's vehicle.
- A driver cannot accept or progress a trip after licence, vehicle approval, or required documents expire or are revoked.
- A customer cannot cancel another customer's booking or update a driver's trip status.
- A driver cannot start without the correct pickup code, and cannot complete before starting.
- Repeated cancellation, status update, webhook, and refund events must be idempotent.
- A cancelled, completed, expired, or revoked trip-sharing link must no longer return live trip information.
- No parcel or motorcycle passenger ride may enter this car-only pilot.

## Real-device acceptance (must be recorded separately)

Use two disposable pilot accounts and one approved test driver/vehicle, only after the pilot environment is confirmed isolated from production data. On iPhone Safari, repeat the full journey with a second device/browser for the driver. Record build/commit, device and iOS version, timestamps, booking reference, expected/actual result, and any failure. Do not attach identity documents, card details, passwords, or live passenger location to GitHub issues.

## Go/no-go evidence

A pilot is blocked until the exact city and car-ride mode have documentary approval for legal authority, permits, insurance liability, driver verification, vehicle roadworthiness, safety plan, emergency response and staffed customer support. A passing CI run is not evidence of those real-world approvals. Keep public bookings disabled until the authorized operator signs the city-specific approval record.
