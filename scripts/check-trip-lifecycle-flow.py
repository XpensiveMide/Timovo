#!/usr/bin/env python3
"""Static regression checks for TIMOVO passenger-to-driver trip lifecycle."""
from pathlib import Path
import sys
app=Path("index.html").read_text()
dispatch=Path("supabase/migrations/202612100001_vehicle_verification_foundation.sql").read_text()
trip=Path("supabase/migrations/20261214060000_trip_pickup_verification_pin.sql").read_text()
lock=Path("supabase/migrations/20261216061000_lock_accepted_booking_driver_vehicle_and_fare.sql").read_text()
fare=Path("supabase/migrations/20261216042651_enforce_driver_set_fares_only.sql").read_text()
vehicle_review=Path("supabase/migrations/20261223150000_passenger_vehicle_approval_gate.sql").read_text()
verification=Path("supabase/migrations/20270101000400_align_passenger_driver_verification_badges.sql").read_text()
accept_start=dispatch.index("create or replace function public.customer_accept_driver_offer")
accept_end=dispatch.index("$function$;",accept_start)
accept=dispatch[accept_start:accept_end]
status_start=trip.index("create function public.driver_update_trip_status")
status_end=trip.index("$function$;",status_start)
status=trip[status_start:status_end]
checks={
 "passenger acceptance is restricted to the booking owner": "v_booking.customer_id is distinct from v_customer_id" in accept,
 "only pending unassigned bookings can be accepted": "v_booking.status <> 'pending'" in accept and "v_booking.driver_id is not null" in accept,
 "driver approval and availability are rechecked at acceptance": "v_driver.verification_status <> 'approved'" in accept and "v_driver.is_available is distinct from true" in accept,
 "driver must serve the booking's active city": "v_driver.operating_state" in accept and "v_driver.operating_city" in accept and "s.is_active = true" in accept,
 "exact approved vehicle is locked to the accepted booking": "v_vehicle_id := v_offer.vehicle_id" in accept and "v.verification_status = 'approved'" in accept,
 "accepted fare comes from driver's submitted offer": "agreed_fare = v_offer.offered_fare" in accept,
 "driver is taken offline after assignment": "update public.drivers set is_available = false" in accept,
 "assignment identity and agreed fare are immutable": "new.driver_id is distinct from old.driver_id" in lock and "new.vehicle_id is distinct from old.vehicle_id" in lock and "new.agreed_fare is distinct from old.agreed_fare" in lock,
 "driver arrival requires accepted status": "p_next_status = 'arrived' and v_booking.status <> 'accepted'" in status,
 "trip start requires arrived status": "p_next_status = 'in_progress' and v_booking.status <> 'arrived'" in status,
 "trip completion requires in-progress status": "p_next_status = 'completed' and v_booking.status <> 'in_progress'" in status,
 "trip start rechecks current driver licence and approval": "public.driver_has_current_license(v_driver_id)" in status and "v_driver.verification_status <> 'approved'" in status,
 "trip start rechecks the exact approved vehicle documents": "public.vehicle_has_current_documents(v.id)" in status and "v.id = v_booking.vehicle_id" in status,
 "passenger pickup code is private and six digits": "pickup_code text not null check (pickup_code ~ '^[0-9]{6}$')" in trip and "public.customer_get_pickup_code" in trip,
 "pickup code attempts are rate limited": "attempt_count between 0 and 5" in trip and "interval '15 minutes'" in status,
 "driver UI treats an unsuccessful pickup verification as failure": "updateData?.ok === false" in app and "updateData.message" in app,
 "driver UI sends the pickup code to the secure status RPC": 'db.rpc("driver_update_trip_status"' in app and "p_pickup_code: pickupCode" in app,
 "driver-set fare controls disable passenger counteroffers": "new.negotiation_enabled := false" in fare and "new.passenger_counter_fare := null" in fare,
 "passenger vehicle confirmation remains safely feature-flagged off": "values ('passenger_vehicle_approval',false)" in vehicle_review and "if not private.timovo_passenger_vehicle_approval_enabled() then" in vehicle_review,
 "passenger counterpart badge requires current driver licence": "public.driver_has_current_license(d.id)" in verification,
 "assigned-driver details do not show verified after licence expiry": verification.count("public.driver_has_current_license(d.id)") >= 3,
}
failed=[]
for label,ok in checks.items():
 print(("PASS" if ok else "FAIL")+" — "+label)
 if not ok: failed.append(label)
print(f"\n{len(checks)-len(failed)}/{len(checks)} trip lifecycle source checks passed")
sys.exit(bool(failed))
