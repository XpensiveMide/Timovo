#!/usr/bin/env python3
"""Disposable local Supabase Auth, TOTP MFA, and private Storage integration test.

Creates only synthetic users and one fake PDF in the local CI Supabase stack.
Never points at the hosted TIMOVO project.
"""
import base64
import concurrent.futures
import hashlib
import hmac
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid


def fail(message):
    raise SystemExit(f"FAIL: {message}")


def request(method, url, headers=None, body=None, expected=None):
    data = body
    if isinstance(body, (dict, list)):
        data = json.dumps(body).encode()
        headers = {**(headers or {}), "Content-Type": "application/json"}
    req = urllib.request.Request(url, data=data, headers=headers or {}, method=method)
    try:
        with urllib.request.urlopen(req, timeout=20) as response:
            status, payload = response.status, response.read()
    except urllib.error.HTTPError as exc:
        status, payload = exc.code, exc.read()
    if expected is not None and status not in expected:
        fail(f"{method} {urllib.parse.urlparse(url).path} returned HTTP {status}; expected {sorted(expected)}; body={payload[:400]!r}")
    try:
        parsed = json.loads(payload) if payload else {}
    except Exception:
        parsed = payload
    return status, parsed, payload


def totp(secret):
    key = base64.b32decode(secret.upper() + "=" * ((8 - len(secret) % 8) % 8))
    counter = int(time.time()) // 30
    digest = hmac.new(key, counter.to_bytes(8, "big"), hashlib.sha1).digest()
    offset = digest[-1] & 0x0F
    number = (int.from_bytes(digest[offset:offset + 4], "big") & 0x7fffffff) % 1_000_000
    return f"{number:06d}"


def main():
    status = subprocess.run(
        ["supabase", "status", "-o", "env"],
        check=True, capture_output=True, text=True, timeout=30
    ).stdout
    values = {}
    for line in status.splitlines():
        match = re.match(r'^\s*(API_URL|ANON_KEY|SERVICE_ROLE_KEY)\s*=\s*["\']?(.*?)["\']?\s*$', line)
        if match:
            values[match.group(1)] = match.group(2)
    api = values.get("API_URL")
    anon = values.get("ANON_KEY")
    service = values.get("SERVICE_ROLE_KEY")
    if not all((api, anon, service)):
        fail("Supabase CLI did not expose local API URL and local keys")
    api = api.rstrip("/")
    anon_headers = {"apikey": anon}
    service_headers = {"apikey": service, "Authorization": f"Bearer {service}"}

    # The hosted TIMOVO auth.users trigger is outside the public-schema dump.
    # Recreate that exact integration hook in this disposable local stack so
    # Auth-created synthetic users receive the same customer profile as live.
    db_url = os.environ.get("LOCAL_DB_URL")
    if not db_url:
        fail("LOCAL_DB_URL is missing")
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users; "
         "CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users "
         "FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();"],
        check=True, capture_output=True, text=True, timeout=20
    )

    run_tag = uuid.uuid4().hex[:12]
    password = "T!movo-CI-" + uuid.uuid4().hex + "aA9"
    users = {}
    for role in ("admin", "driver", "other", "observer"):
        email = f"{role}-{run_tag}@timovo.invalid"
        _, created, _ = request(
            "POST", f"{api}/auth/v1/admin/users",
            {**service_headers}, {"email": email, "password": password, "email_confirm": True},
            expected={200, 201}
        )
        user_id = (created.get("user") or created).get("id")
        if not user_id:
            fail(f"Auth did not return the synthetic {role} user ID")
        _, session, _ = request(
            "POST", f"{api}/auth/v1/token?grant_type=password",
            anon_headers, {"email": email, "password": password}, expected={200}
        )
        if not session.get("access_token"):
            fail(f"Password sign-in did not return a token for {role}")
        users[role] = {"id": user_id, "token": session["access_token"]}
    print("PASS: local GoTrue created four synthetic users, matching profiles, and password sign-in succeeded")

    # Exercise actual profile and driver/vehicle ownership policies with local sessions.
    def rest(method, table, token, body=None, query="", expected=None, prefer=None):
        headers = {"apikey": anon, "Authorization": f"Bearer {token}"}
        if prefer:
            headers["Prefer"] = prefer
        url = f"{api}/rest/v1/{table}" + (f"?{query}" if query else "")
        return request(method, url, headers, body, expected=expected)

    driver_id = users["driver"]["id"]
    other_id = users["other"]["id"]
    own_profile_code, own_profile, _ = rest(
        "GET", "profiles", users["driver"]["token"],
        query=f"id=eq.{driver_id}&select=id,full_name,role", expected={200}
    )
    if not isinstance(own_profile, list) or len(own_profile) != 1:
        fail("Driver could not read the profile created for its own Auth account")
    _, other_profile, _ = rest(
        "GET", "profiles", users["other"]["token"],
        query=f"id=eq.{driver_id}&select=id", expected={200}
    )
    if other_profile != []:
        fail("Unrelated user could read another user's profile")
    _, updated_profile, _ = rest(
        "PATCH", "profiles", users["driver"]["token"],
        {"full_name": "TIMOVO Synthetic Driver"},
        query=f"id=eq.{driver_id}&select=id,full_name",
        expected={200}, prefer="return=representation"
    )
    if not isinstance(updated_profile, list) or len(updated_profile) != 1:
        fail("Driver could not update its own profile")
    _, cross_profile_update, _ = rest(
        "PATCH", "profiles", users["other"]["token"],
        {"full_name": "Unauthorized Change"},
        query=f"id=eq.{driver_id}&select=id",
        expected={200}, prefer="return=representation"
    )
    if cross_profile_update != []:
        fail("Unrelated user modified another user's profile")
    print("PASS: profile RLS permits owner read/update and blocks cross-user access")

    _, driver_insert, _ = rest(
        "POST", "drivers", users["driver"]["token"],
        {"id": driver_id, "verification_status": "pending", "is_available": False,
         "vehicle_arrangement": "no_vehicle", "operating_state": "Ekiti",
         "operating_city": "Igbara-Odo"},
        expected={201}, prefer="return=representation"
    )
    if not isinstance(driver_insert, list) or len(driver_insert) != 1:
        fail("Driver could not create its own pending driver application")
    _, own_driver, _ = rest(
        "GET", "drivers", users["driver"]["token"],
        query=f"id=eq.{driver_id}&select=id,verification_status,is_available", expected={200}
    )
    if not isinstance(own_driver, list) or len(own_driver) != 1:
        fail("Driver could not read its own driver record")
    if own_driver[0].get("id") != driver_id:
        fail("Driver application ID did not match the authenticated account")
    _, arrangement_result, _ = rest(
        "POST", "rpc/driver_save_vehicle_access_details",
        users["driver"]["token"], {"p_arrangement": "own_vehicle"}, expected={200}
    )
    if not isinstance(arrangement_result, dict) or arrangement_result.get("vehicle_arrangement") != "own_vehicle":
        fail("Driver could not save the own-vehicle arrangement before registering a vehicle")
    _, arranged_driver, _ = rest(
        "GET", "drivers", users["driver"]["token"],
        query=f"id=eq.{driver_id}&select=id,vehicle_arrangement", expected={200}
    )
    if (not isinstance(arranged_driver, list) or len(arranged_driver) != 1
            or arranged_driver[0].get("id") != users["driver"]["id"]
            or arranged_driver[0].get("vehicle_arrangement") != "own_vehicle"):
        fail(f"Authenticated driver row is not visible with own_vehicle arrangement before vehicle registration: {arranged_driver!r}")
    _, hidden_driver, _ = rest(
        "GET", "drivers", users["other"]["token"],
        query=f"id=eq.{driver_id}&select=id", expected={200}
    )
    if hidden_driver != []:
        fail("Unrelated user could read another driver's private record")
    _, forged_driver, _ = rest(
        "POST", "drivers", users["other"]["token"],
        {"id": driver_id, "verification_status": "pending", "is_available": False},
        expected={401, 403}
    )
    print("PASS: driver application ownership is enforced; unrelated user cannot read or register as another driver")

    # Diagnose each live vehicle INSERT policy predicate under the same local
    # authenticated role and JWT identity before attempting the REST insert.
    # This is read-only and runs only against the disposable CI database.
    policy_diagnostic_sql = f"""
    BEGIN;
    SET LOCAL ROLE authenticated;
    SELECT set_config('request.jwt.claims',
      '{{"sub":"{driver_id}","role":"authenticated","aal":"aal1"}}', true);
    SELECT set_config('request.jwt.claim.sub', '{driver_id}', true);
    SELECT
      auth.uid() AS effective_auth_uid,
      ('{driver_id}'::uuid = auth.uid()) AS driver_id_matches_auth,
      EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = auth.uid()) AS own_driver_row_visible,
      NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = auth.uid()) AS not_admin,
      (('{driver_id}'::uuid = auth.uid())
       AND EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = auth.uid())
       AND NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = auth.uid())) AS full_insert_check,
      (SELECT vehicle_arrangement FROM public.drivers WHERE id = auth.uid()) AS vehicle_arrangement,
      pg_has_role(current_user, 'authenticated', 'member') AS authenticated_role_active;
    ROLLBACK;
    """
    policy_diagnostic = subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", policy_diagnostic_sql],
        check=True, capture_output=True, text=True, timeout=20
    )
    print("Vehicle INSERT policy diagnostic (synthetic identity only):")
    print(policy_diagnostic.stdout)
    vehicle_policy_dump = subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT policyname, permissive, roles, cmd, with_check "
         "FROM pg_policies WHERE schemaname='public' AND tablename='vehicles' "
         "AND cmd='INSERT' ORDER BY policyname"],
        check=True, capture_output=True, text=True, timeout=20
    )
    print("Vehicle INSERT policy definition in disposable CI database:")
    print(vehicle_policy_dump.stdout)
    all_vehicle_policies = subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT policyname, permissive, roles, cmd, qual, with_check "
         "FROM pg_policies WHERE schemaname='public' AND tablename='vehicles' "
         "ORDER BY policyname, cmd"],
        check=True, capture_output=True, text=True, timeout=20
    )
    print("All vehicle RLS policies (including restrictive and ALL-command policies):")
    print(all_vehicle_policies.stdout)
    vehicle_triggers = subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT tgname, pg_get_triggerdef(oid) FROM pg_trigger "
         "WHERE tgrelid='public.vehicles'::regclass AND NOT tgisinternal ORDER BY tgname"],
        check=True, capture_output=True, text=True, timeout=20
    )
    print("Vehicle triggers in disposable CI database:")
    print(vehicle_triggers.stdout)

    vehicle_payload = {
        "driver_id": driver_id, "vehicle_type": "car", "make": "Toyota",
        "model": "Corolla", "color": "Silver",
        "plate_number": f"CI-{run_tag[:8].upper()}"
    }
    # Vehicle INSERT is intentionally not paired with a SELECT policy that
    # permits INSERT ... RETURNING. Match the production client's minimal
    # response, then verify visibility with a separate owner-authenticated GET.
    rest(
        "POST", "vehicles", users["driver"]["token"], vehicle_payload,
        expected={201}, prefer="return=minimal"
    )
    _, own_vehicle, _ = rest(
        "GET", "vehicles", users["driver"]["token"],
        query=(f"driver_id=eq.{driver_id}&plate_number=eq.{vehicle_payload['plate_number']}"
               "&select=id,verification_status"), expected={200}
    )
    if not isinstance(own_vehicle, list) or len(own_vehicle) != 1:
        fail("Driver could not reload its own newly registered vehicle")
    vehicle_id = own_vehicle[0].get("id")
    if not vehicle_id or own_vehicle[0].get("verification_status") != "pending":
        fail("New vehicle did not remain pending verification")
    _, hidden_vehicle, _ = rest(
        "GET", "vehicles", users["other"]["token"],
        query=f"id=eq.{vehicle_id}&select=id", expected={200}
    )
    if hidden_vehicle != []:
        fail("Unrelated user could read another driver's vehicle")
    _, forged_vehicle, _ = rest(
        "POST", "vehicles", users["other"]["token"],
        vehicle_payload, expected={401, 403}
    )
    print("PASS: vehicle registration is owner-only, starts pending, and is hidden from unrelated users")

    # Exercise passenger booking creation, visibility, and offer restrictions locally.
    # Seed one synthetic active service locality in the disposable database only.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "INSERT INTO public.service_cities (city,state,country,is_active) "
         "VALUES ('Igbara-Odo','Ekiti','Nigeria',true) "
         "ON CONFLICT (city,state,country) DO UPDATE SET is_active=true"],
        check=True, capture_output=True, text=True, timeout=20
    )
    passenger_id = users["other"]["id"]
    booking_payload = {
        "customer_id": passenger_id, "service_type": "ride",
        "pickup": "TIMOVO CI pickup", "destination": "TIMOVO CI destination",
        "city": "Igbara-Odo", "state": "Ekiti", "vehicle_type": "car",
        "customer_offer": 1500, "status": "pending"
    }
    _, booking_insert, _ = rest(
        "POST", "bookings", users["other"]["token"], booking_payload,
        expected={201}, prefer="return=representation"
    )
    if not isinstance(booking_insert, list) or len(booking_insert) != 1:
        fail("Passenger could not create its own pending booking")
    booking_id = booking_insert[0].get("id")
    if not booking_id or booking_insert[0].get("status") != "pending" or booking_insert[0].get("driver_id") is not None:
        fail("New passenger booking did not remain pending and unassigned")
    _, passenger_booking, _ = rest(
        "GET", "bookings", users["other"]["token"],
        query=f"id=eq.{booking_id}&select=id,customer_id,status,driver_id", expected={200}
    )
    if not isinstance(passenger_booking, list) or len(passenger_booking) != 1:
        fail("Passenger could not read its own booking")
    for role in ("driver", "observer"):
        _, hidden_booking, _ = rest(
            "GET", "bookings", users[role]["token"],
            query=f"id=eq.{booking_id}&select=id", expected={200}
        )
        if hidden_booking != []:
            fail(f"Unapproved/nonparticipant {role} could read the pending booking")
    _, unauthorized_booking_update, _ = rest(
        "PATCH", "bookings", users["observer"]["token"],
        {"status": "cancelled"},
        query=f"id=eq.{booking_id}&select=id", expected={200},
        prefer="return=representation"
    )
    if unauthorized_booking_update != []:
        fail("Unrelated user changed another passenger's booking")
    _, forged_booking, _ = rest(
        "POST", "bookings", users["observer"]["token"],
        {**booking_payload, "customer_id": passenger_id},
        expected={400, 401, 403}
    )
    _, ineligible_offer, _ = rest(
        "POST", "driver_offers", users["driver"]["token"],
        {"booking_id": booking_id, "driver_id": users["driver"]["id"],
         "offered_fare": 1500},
        expected={400, 401, 403}
    )
    print("PASS: passenger booking ownership, nonparticipant privacy, immutable assignment, and unapproved-driver offer denial")

    # Exercise a real passenger counteroffer below the driver's private minimum.
    # The synthetic offer is seeded with lifecycle triggers disabled only in this
    # disposable CI database; the RPCs themselves run through real local Auth JWTs.
    seed_offer = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
         "BEGIN; ALTER TABLE public.driver_offers DISABLE TRIGGER USER; "
         f"INSERT INTO public.driver_offers "
         f"(booking_id,driver_id,offered_fare,vehicle_id,status,negotiation_enabled) "
         f"VALUES ('{booking_id}','{driver_id}',1500,NULL,'pending',true) RETURNING id; "
         "ALTER TABLE public.driver_offers ENABLE TRIGGER USER; COMMIT;"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip().splitlines()
    offer_id = next((line.strip() for line in reversed(seed_offer) if re.fullmatch(
        r"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}", line.strip()
    )), None)
    if not offer_id:
        fail("Could not seed the synthetic pending driver offer")
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         f"INSERT INTO public.driver_offer_private_terms (offer_id,driver_id,minimum_fare) "
         f"VALUES ('{offer_id}','{driver_id}',1400)"],
        check=True, capture_output=True, text=True, timeout=20
    )
    _, passenger_counter, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_counter_driver_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}"},
        {"p_offer_id": offer_id, "p_counter_fare": 1100}, expected={200}
    )
    if passenger_counter.get("negotiation_status") != "countered":
        fail("Passenger counteroffer below the driver's private minimum was not accepted for driver review")
    _, passenger_private_terms, _ = rest(
        "GET", "driver_offer_private_terms", users["other"]["token"],
        query=f"offer_id=eq.{offer_id}&select=minimum_fare", expected={200}
    )
    if passenger_private_terms != []:
        fail("Passenger could read the driver's private minimum fare")
    _, driver_private_terms, _ = rest(
        "GET", "driver_offer_private_terms", users["driver"]["token"],
        query=f"offer_id=eq.{offer_id}&select=minimum_fare", expected={200}
    )
    if not isinstance(driver_private_terms, list) or len(driver_private_terms) != 1 or float(driver_private_terms[0].get("minimum_fare", 0)) != 1400:
        fail("Driver could not read its own private minimum fare")
    _, unauthorized_counter, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_counter_driver_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['observer']['token']}"},
        {"p_offer_id": offer_id, "p_counter_fare": 1200}, expected={400, 403}
    )
    # Capture the booking state after the passenger counteroffer and immediately
    # before the driver's decline RPC. This isolates lifecycle-trigger side effects
    # in the disposable database without resetting or masking the state.
    booking_state_before_decline = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
         f"SELECT status || '|' || coalesce(driver_id::text,'NULL') "
         f"FROM public.bookings WHERE id='{booking_id}'"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip()
    print(f"Booking state after passenger counteroffer, before driver decline: {booking_state_before_decline}")
    offer_state_before_decline = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
         f"SELECT status || '|' || negotiation_status || '|' || coalesce(passenger_counter_fare::text,'NULL') || '|' || driver_id::text "
         f"FROM public.driver_offers WHERE id='{offer_id}'"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip()
    print(f"Offer state after passenger counteroffer, before driver decline: {offer_state_before_decline}")
    if offer_state_before_decline != f"pending|countered|1100|{driver_id}":
        fail("Passenger counteroffer did not leave the expected pending driver-offer state")
    if booking_state_before_decline != "pending|NULL":
        fail("Passenger counteroffer unexpectedly changed booking assignment/status before driver response")

    _, driver_decline, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_respond_to_counteroffer",
        {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"},
        {"p_offer_id": offer_id, "p_accept": False}, expected={200}
    )
    if driver_decline.get("negotiation_status") != "rejected":
        fail("Driver could not decline a passenger counteroffer below the private minimum")
    _, offer_after_decline, _ = rest(
        "GET", "driver_offers", users["other"]["token"],
        query=f"id=eq.{offer_id}&select=id,status,negotiation_status,offered_fare,passenger_counter_fare",
        expected={200}
    )
    if not isinstance(offer_after_decline, list) or len(offer_after_decline) != 1:
        fail("Passenger could not read the declined offer state")
    final_offer = offer_after_decline[0]
    if final_offer.get("status") != "pending" or final_offer.get("negotiation_status") != "rejected" or float(final_offer.get("offered_fare", 0)) != 1500:
        fail("Declining a below-minimum counteroffer did not preserve the original pending fare")
    _, booking_after_decline, _ = rest(
        "GET", "bookings", users["other"]["token"],
        query=f"id=eq.{booking_id}&select=id,status,driver_id,agreed_fare", expected={200}
    )
    if not isinstance(booking_after_decline, list) or len(booking_after_decline) != 1 or booking_after_decline[0].get("status") != "pending" or booking_after_decline[0].get("driver_id") is not None or booking_after_decline[0].get("agreed_fare") is not None:
        fail("Counteroffer decline unexpectedly assigned the trip or changed the booking fare")
    print("PASS: passenger counteroffer below private minimum, private-term RLS, ownership, driver decline, and original-fare preservation")

    # Now test the full, successful driver-counter path using a second synthetic
    # booking and verified synthetic documents in this disposable local database.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "BEGIN; "
         "ALTER TABLE public.drivers DISABLE TRIGGER USER; "
         f"UPDATE public.drivers SET verification_status='approved', is_available=true, "
         f"operating_state='Ekiti', operating_city='Igbara-Odo' WHERE id='{driver_id}'; "
         "ALTER TABLE public.drivers ENABLE TRIGGER USER; "
         "ALTER TABLE public.vehicles DISABLE TRIGGER USER; "
         f"UPDATE public.vehicles SET verification_status='approved' WHERE id='{vehicle_id}'; "
         "ALTER TABLE public.vehicles ENABLE TRIGGER USER; "
         "ALTER TABLE public.driver_verification_documents DISABLE TRIGGER USER; "
         f"INSERT INTO public.driver_verification_documents "
         f"(driver_id,document_type,object_path,review_status,valid_until) VALUES "
         f"('{driver_id}','drivers_license','{driver_id}/ci-license.pdf','approved',CURRENT_DATE + 365); "
         "ALTER TABLE public.driver_verification_documents ENABLE TRIGGER USER; "
         "ALTER TABLE public.vehicle_verification_documents DISABLE TRIGGER USER; "
         f"INSERT INTO public.vehicle_verification_documents "
         f"(vehicle_id,driver_id,document_type,object_path,review_status,valid_until) VALUES "
         f"('{vehicle_id}','{driver_id}','vehicle_registration','{driver_id}/{vehicle_id}/ci-registration.pdf','approved',NULL), "
         f"('{vehicle_id}','{driver_id}','insurance','{driver_id}/{vehicle_id}/ci-insurance.pdf','approved',CURRENT_DATE + 365); "
         "ALTER TABLE public.vehicle_verification_documents ENABLE TRIGGER USER; "
         "COMMIT;"],
        check=True, capture_output=True, text=True, timeout=20
    )
    second_booking_payload = {**booking_payload,
        "pickup": "TIMOVO CI fare negotiation pickup",
        "destination": "TIMOVO CI fare negotiation destination"}
    _, second_booking_insert, _ = rest(
        "POST", "bookings", users["other"]["token"], second_booking_payload,
        expected={201}, prefer="return=representation"
    )
    if not isinstance(second_booking_insert, list) or len(second_booking_insert) != 1:
        fail("Passenger could not create the synthetic fare-negotiation booking")
    second_booking_id = second_booking_insert[0].get("id")
    if not second_booking_id:
        fail("Synthetic fare-negotiation booking did not return an ID")
    _, submitted_offer, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_submit_fare_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"},
        {"p_booking_id": second_booking_id, "p_offered_fare": 2000,
         "p_minimum_fare": 1500, "p_vehicle_id": vehicle_id}, expected={200}
    )
    if not isinstance(submitted_offer, str) or not re.fullmatch(
        r"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}", submitted_offer
    ):
        fail("Driver could not submit a fare with a private minimum through the real RPC")
    _, second_passenger_counter, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_counter_driver_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}"},
        {"p_offer_id": submitted_offer, "p_counter_fare": 1300}, expected={200}
    )
    if second_passenger_counter.get("negotiation_status") != "countered":
        fail("Passenger counteroffer was not recorded for the verified driver")
    _, driver_revision, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_counter_customer_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"},
        {"p_offer_id": submitted_offer, "p_counter_fare": 1700}, expected={200}
    )
    if driver_revision.get("negotiation_status") != "driver_countered":
        fail("Driver could not counter above the private minimum and passenger offer")
    _, accepted_revision, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_accept_driver_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}"},
        {"p_offer_id": submitted_offer}, expected={200}
    )
    if accepted_revision.get("status") != "accepted" or float(accepted_revision.get("agreed_fare", 0)) != 1700:
        fail("Passenger acceptance did not assign the mutually accepted driver counter fare")
    _, accepted_booking, _ = rest(
        "GET", "bookings", users["other"]["token"],
        query=f"id=eq.{second_booking_id}&select=id,status,driver_id,vehicle_id,agreed_fare",
        expected={200}
    )
    if not isinstance(accepted_booking, list) or len(accepted_booking) != 1:
        fail("Passenger could not read the accepted synthetic booking")
    accepted_row = accepted_booking[0]
    if accepted_row.get("status") != "accepted" or accepted_row.get("driver_id") != driver_id or accepted_row.get("vehicle_id") != vehicle_id or float(accepted_row.get("agreed_fare", 0)) != 1700:
        fail("Accepted booking did not persist the correct driver, verified vehicle, and agreed counter fare")
    print("PASS: verified driver submits private minimum, counters passenger, and passenger acceptance atomically assigns the agreed counter fare")

    # The previous acceptance correctly took the synthetic driver offline.
    # Restore availability only in this disposable CI database before the next isolated trip.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "BEGIN; ALTER TABLE public.drivers DISABLE TRIGGER USER; "
         f"UPDATE public.drivers SET is_available=true WHERE id='{driver_id}'; "
         "ALTER TABLE public.drivers ENABLE TRIGGER USER; COMMIT;"],
        check=True, capture_output=True, text=True, timeout=20
    )

    # Verify the driver can accept a passenger counteroffer at/above the private minimum.
    third_booking_payload = {**booking_payload,
        "pickup": "TIMOVO CI driver-accept counter pickup",
        "destination": "TIMOVO CI driver-accept counter destination"}
    _, third_booking_insert, _ = rest(
        "POST", "bookings", users["other"]["token"], third_booking_payload,
        expected={201}, prefer="return=representation"
    )
    if not isinstance(third_booking_insert, list) or len(third_booking_insert) != 1:
        fail("Passenger could not create the driver-accept counteroffer booking")
    third_booking_id = third_booking_insert[0].get("id")
    _, third_offer, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_submit_fare_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"},
        {"p_booking_id": third_booking_id, "p_offered_fare": 2000,
         "p_minimum_fare": 1500, "p_vehicle_id": vehicle_id}, expected={200}
    )
    if not isinstance(third_offer, str):
        fail("Driver could not submit the third synthetic fare offer")
    request(
        "POST", f"{api}/rest/v1/rpc/customer_counter_driver_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}"},
        {"p_offer_id": third_offer, "p_counter_fare": 1600}, expected={200}
    )
    _, driver_accept_counter, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_respond_to_counteroffer",
        {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"},
        {"p_offer_id": third_offer, "p_accept": True}, expected={200}
    )
    if driver_accept_counter.get("status") != "accepted" or float(driver_accept_counter.get("agreed_fare", 0)) != 1600:
        fail("Driver acceptance did not atomically assign the passenger counteroffer fare")
    _, third_booking_state, _ = rest(
        "GET", "bookings", users["other"]["token"],
        query=f"id=eq.{third_booking_id}&select=id,status,driver_id,agreed_fare", expected={200}
    )
    if not isinstance(third_booking_state, list) or len(third_booking_state) != 1:
        fail("Passenger could not read the driver-accepted counteroffer booking")
    third_row = third_booking_state[0]
    if third_row.get("status") != "accepted" or third_row.get("driver_id") != driver_id or float(third_row.get("agreed_fare", 0)) != 1600:
        fail("Driver-accepted passenger counteroffer did not persist the agreed fare and assignment")
    print("PASS: driver accepts passenger counteroffer at/above private minimum and trip is assigned at that exact fare")

    # Restore only the synthetic driver's availability between isolated CI trips.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "BEGIN; ALTER TABLE public.drivers DISABLE TRIGGER USER; "
         f"UPDATE public.drivers SET is_available=true WHERE id='{driver_id}'; "
         "ALTER TABLE public.drivers ENABLE TRIGGER USER; COMMIT;"],
        check=True, capture_output=True, text=True, timeout=20
    )

    # Verify passenger decline of a driver's revised fare preserves the original
    # quote, which the passenger can then accept at the original amount.
    fourth_booking_payload = {**booking_payload,
        "pickup": "TIMOVO CI passenger-decline revised fare pickup",
        "destination": "TIMOVO CI passenger-decline revised fare destination"}
    _, fourth_booking_insert, _ = rest(
        "POST", "bookings", users["other"]["token"], fourth_booking_payload,
        expected={201}, prefer="return=representation"
    )
    if not isinstance(fourth_booking_insert, list) or len(fourth_booking_insert) != 1:
        fail("Passenger could not create the passenger-decline revised fare booking")
    fourth_booking_id = fourth_booking_insert[0].get("id")
    _, fourth_offer, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_submit_fare_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"},
        {"p_booking_id": fourth_booking_id, "p_offered_fare": 2000,
         "p_minimum_fare": 1500, "p_vehicle_id": vehicle_id}, expected={200}
    )
    if not isinstance(fourth_offer, str):
        fail("Driver could not submit the fourth synthetic fare offer")
    request(
        "POST", f"{api}/rest/v1/rpc/customer_counter_driver_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}"},
        {"p_offer_id": fourth_offer, "p_counter_fare": 1300}, expected={200}
    )
    request(
        "POST", f"{api}/rest/v1/rpc/driver_counter_customer_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"},
        {"p_offer_id": fourth_offer, "p_counter_fare": 1700}, expected={200}
    )
    _, passenger_decline_revision, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_decline_driver_counteroffer",
        {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}"},
        {"p_offer_id": fourth_offer}, expected={200}
    )
    if passenger_decline_revision.get("negotiation_status") != "driver_counter_declined":
        fail("Passenger decline of the driver's revised fare was not recorded")
    _, original_fare_accept, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_accept_driver_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}"},
        {"p_offer_id": fourth_offer}, expected={200}
    )
    if original_fare_accept.get("status") != "accepted" or float(original_fare_accept.get("agreed_fare", 0)) != 2000:
        fail("Passenger could not accept the original driver fare after declining the revised fare")
    _, fourth_booking_state, _ = rest(
        "GET", "bookings", users["other"]["token"],
        query=f"id=eq.{fourth_booking_id}&select=id,status,driver_id,agreed_fare", expected={200}
    )
    if not isinstance(fourth_booking_state, list) or len(fourth_booking_state) != 1:
        fail("Passenger could not read the original-fare acceptance booking")
    fourth_row = fourth_booking_state[0]
    if fourth_row.get("status") != "accepted" or fourth_row.get("driver_id") != driver_id or float(fourth_row.get("agreed_fare", 0)) != 2000:
        fail("Original fare was not preserved and assigned after passenger declined driver's revision")
    print("PASS: passenger declines driver's revised fare and can then accept the unchanged original fare")

    # A cancelled booking must invalidate an otherwise pending driver offer.
    # This is a real RPC rejection using synthetic identities in the disposable local stack.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "BEGIN; ALTER TABLE public.drivers DISABLE TRIGGER USER; "
         f"UPDATE public.drivers SET is_available=true WHERE id='{driver_id}'; "
         "ALTER TABLE public.drivers ENABLE TRIGGER USER; COMMIT;"],
        check=True, capture_output=True, text=True, timeout=20
    )
    stale_booking_payload = {**booking_payload,
        "pickup": "TIMOVO CI stale-offer pickup",
        "destination": "TIMOVO CI stale-offer destination"}
    _, stale_booking_insert, _ = rest(
        "POST", "bookings", users["other"]["token"], stale_booking_payload,
        expected={201}, prefer="return=representation"
    )
    if not isinstance(stale_booking_insert, list) or len(stale_booking_insert) != 1:
        fail("Passenger could not create the stale-offer test booking")
    stale_booking_id = stale_booking_insert[0].get("id")
    _, stale_offer_id, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_submit_fare_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"},
        {"p_booking_id": stale_booking_id, "p_offered_fare": 2000,
         "p_minimum_fare": 1500, "p_vehicle_id": vehicle_id}, expected={200}
    )
    if not isinstance(stale_offer_id, str):
        fail("Driver could not submit the synthetic stale-offer test fare")
    # Seed the cancelled state directly in the disposable local DB. The
    # production-facing passenger table policy intentionally does not expose
    # arbitrary status updates; this test isolates stale-offer acceptance.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "BEGIN; ALTER TABLE public.bookings DISABLE TRIGGER USER; "
         f"UPDATE public.bookings SET status='cancelled' WHERE id='{stale_booking_id}'; "
         "ALTER TABLE public.bookings ENABLE TRIGGER USER; COMMIT;"],
        check=True, capture_output=True, text=True, timeout=20
    )
    _, cancelled_booking, _ = rest(
        "GET", "bookings", users["other"]["token"],
        query=f"id=eq.{stale_booking_id}&select=id,status,driver_id",
        expected={200}
    )
    if not isinstance(cancelled_booking, list) or len(cancelled_booking) != 1 or cancelled_booking[0].get("status") != "cancelled":
        fail("Could not seed and verify the cancelled synthetic stale-offer booking")
    _, stale_accept, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_accept_driver_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}"},
        {"p_offer_id": stale_offer_id}, expected={400, 403, 409}
    )
    _, stale_booking_after, _ = rest(
        "GET", "bookings", users["other"]["token"],
        query=f"id=eq.{stale_booking_id}&select=id,status,driver_id,agreed_fare", expected={200}
    )
    if not isinstance(stale_booking_after, list) or len(stale_booking_after) != 1:
        fail("Passenger could not verify the cancelled stale-offer booking")
    stale_row = stale_booking_after[0]
    if stale_row.get("status") != "cancelled" or stale_row.get("driver_id") is not None or stale_row.get("agreed_fare") is not None:
        fail("A stale offer changed or assigned the cancelled booking")
    print("PASS: cancelled booking invalidates its pending driver offer; stale acceptance is rejected without assignment")

    # Race the passenger and driver acceptance RPCs against the same
    # countered offer. Both paths must serialize on the booking row; exactly
    # one side may win and the agreed fare must match that winning response.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "BEGIN; ALTER TABLE public.drivers DISABLE TRIGGER USER; "
         f"UPDATE public.drivers SET is_available=true WHERE id='{driver_id}'; "
         "ALTER TABLE public.drivers ENABLE TRIGGER USER; COMMIT;"],
        check=True, capture_output=True, text=True, timeout=20
    )
    race_booking_payload = {**booking_payload,
        "pickup": "TIMOVO CI concurrent acceptance pickup",
        "destination": "TIMOVO CI concurrent acceptance destination"}
    _, race_booking_insert, _ = rest(
        "POST", "bookings", users["other"]["token"], race_booking_payload,
        expected={201}, prefer="return=representation"
    )
    if not isinstance(race_booking_insert, list) or len(race_booking_insert) != 1:
        fail("Passenger could not create the concurrent-acceptance booking")
    race_booking_id = race_booking_insert[0].get("id")
    _, race_offer_id, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_submit_fare_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"},
        {"p_booking_id": race_booking_id, "p_offered_fare": 2000,
         "p_minimum_fare": 1500, "p_vehicle_id": vehicle_id}, expected={200}
    )
    if not isinstance(race_offer_id, str):
        fail("Driver could not submit the concurrent-acceptance offer")
    request(
        "POST", f"{api}/rest/v1/rpc/customer_counter_driver_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}"},
        {"p_offer_id": race_offer_id, "p_counter_fare": 1600}, expected={200}
    )
    def race_accept(role):
        if role == "passenger":
            return request(
                "POST", f"{api}/rest/v1/rpc/customer_accept_driver_offer",
                {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}"},
                {"p_offer_id": race_offer_id}
            )
        return request(
            "POST", f"{api}/rest/v1/rpc/driver_respond_to_counteroffer",
            {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"},
            {"p_offer_id": race_offer_id, "p_accept": True}
        )
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        race_results = list(pool.map(race_accept, ("passenger", "driver")))
    winners = [(status, payload) for status, payload, _ in race_results if 200 <= status < 300]
    losers = [(status, payload) for status, payload, _ in race_results if status >= 400]
    if len(winners) != 1 or len(losers) != 1:
        fail(f"Concurrent passenger/driver acceptance did not produce exactly one winner (HTTP statuses {[r[0] for r in race_results]})")
    _, race_booking_after, _ = rest(
        "GET", "bookings", users["other"]["token"],
        query=f"id=eq.{race_booking_id}&select=id,status,driver_id,agreed_fare",
        expected={200}
    )
    if not isinstance(race_booking_after, list) or len(race_booking_after) != 1:
        fail("Passenger could not inspect the concurrently accepted booking")
    race_row = race_booking_after[0]
    winning_fare = winners[0][1].get("agreed_fare")
    if (race_row.get("status") != "accepted" or race_row.get("driver_id") != driver_id
        or winning_fare is None or float(race_row.get("agreed_fare", 0)) != float(winning_fare)):
        fail("Concurrent acceptance left a mismatched booking assignment or agreed fare")
    _, race_offer_state, _ = rest(
        "GET", "driver_offers", users["other"]["token"],
        query=f"id=eq.{race_offer_id}&select=id,status", expected={200}
    )
    if not isinstance(race_offer_state, list) or len(race_offer_state) != 1 or race_offer_state[0].get("status") != "accepted":
        fail("Concurrent acceptance did not leave the single offer accepted")
    print("PASS: concurrent passenger/driver acceptance is serialized; exactly one RPC wins and the booking/offer agree")


    # Exercise the real live-location write trigger and passenger/driver RLS in the
    # disposable local stack. Bypass only the booking/driver lifecycle triggers while
    # seeding an already-approved synthetic driver and an accepted assigned trip.
    location_seed_sql = f"""
    BEGIN;
    ALTER TABLE public.drivers DISABLE TRIGGER USER;
    UPDATE public.drivers SET verification_status='approved' WHERE id='{driver_id}';
    ALTER TABLE public.drivers ENABLE TRIGGER USER;
    ALTER TABLE public.bookings DISABLE TRIGGER USER;
    UPDATE public.bookings SET driver_id='{driver_id}', status='accepted' WHERE id='{booking_id}';
    ALTER TABLE public.bookings ENABLE TRIGGER USER;
    COMMIT;
    """
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", location_seed_sql],
        check=True, capture_output=True, text=True, timeout=20
    )
    location_payload = {
        "booking_id": booking_id, "driver_id": driver_id,
        "latitude": 7.5, "longitude": 5.0, "accuracy_m": 12.0,
        "heading_deg": 90.0, "speed_mps": 4.0
    }
    _, location_insert, _ = rest(
        "POST", "driver_locations", users["driver"]["token"], location_payload,
        expected={201}, prefer="return=representation"
    )
    if not isinstance(location_insert, list) or len(location_insert) != 1:
        fail("Approved assigned driver could not publish its active-trip location")
    _, passenger_location, _ = rest(
        "GET", "driver_locations", users["other"]["token"],
        query=f"booking_id=eq.{booking_id}&select=booking_id,latitude,longitude",
        expected={200}
    )
    if not isinstance(passenger_location, list) or len(passenger_location) != 1:
        fail("Passenger could not read the assigned driver's live location")
    _, private_location, _ = rest(
        "GET", "driver_locations", users["observer"]["token"],
        query=f"booking_id=eq.{booking_id}&select=booking_id",
        expected={200}
    )
    if private_location != []:
        fail("Unrelated user could read an assigned driver's live location")
    _, forged_location, _ = rest(
        "POST", "driver_locations", users["observer"]["token"],
        location_payload, expected={400, 401, 403}
    )
    _, updated_location, _ = rest(
        "PATCH", "driver_locations", users["driver"]["token"],
        {"latitude": 7.51},
        query=f"booking_id=eq.{booking_id}&select=booking_id,latitude",
        expected={200}, prefer="return=representation"
    )
    if not isinstance(updated_location, list) or len(updated_location) != 1:
        fail("Driver could not update its own active-trip location")
    for trip_status in ("accepted", "arrived", "in_progress"):
        subprocess.run(
            ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
             "BEGIN; ALTER TABLE public.bookings DISABLE TRIGGER USER; "
             f"UPDATE public.bookings SET status='{trip_status}' WHERE id='{booking_id}'; "
             "ALTER TABLE public.bookings ENABLE TRIGGER USER; COMMIT;"],
            check=True, capture_output=True, text=True, timeout=20
        )
        _, visible_location, _ = rest(
            "GET", "driver_locations", users["other"]["token"],
            query=f"booking_id=eq.{booking_id}&select=booking_id",
            expected={200}
        )
        if not isinstance(visible_location, list) or len(visible_location) != 1:
            fail(f"Passenger lost access to the driver's live location during {trip_status}")
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "BEGIN; ALTER TABLE public.bookings DISABLE TRIGGER USER; "
         f"UPDATE public.bookings SET status='completed' WHERE id='{booking_id}'; "
         "ALTER TABLE public.bookings ENABLE TRIGGER USER; COMMIT;"],
        check=True, capture_output=True, text=True, timeout=20
    )
    _, completed_location, _ = rest(
        "GET", "driver_locations", users["other"]["token"],
        query=f"booking_id=eq.{booking_id}&select=booking_id",
        expected={200}
    )
    if completed_location != []:
        fail("Passenger could still read live location after the trip completed")
    rest(
        "DELETE", "driver_locations", users["driver"]["token"],
        query=f"booking_id=eq.{booking_id}", expected={200, 204}
    )
    print("PASS: approved driver location sharing, assigned-passenger privacy, active-trip visibility and stop-sharing RLS")

    # Add only the synthetic admin to the allow-list; no production identities/data exist here.
    admin_id = str(uuid.UUID(users["admin"]["id"]))
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         f"INSERT INTO public.admin_users (user_id) VALUES ('{admin_id}')"],
        check=True, capture_output=True, text=True, timeout=20
    )

    # An allow-listed admin at AAL1 must still fail the actual SECURITY DEFINER check.
    rpc_headers = {
        "apikey": anon,
        "Authorization": f"Bearer {users['admin']['token']}",
    }
    _, aal1_result, _ = request(
        "POST", f"{api}/rest/v1/rpc/is_admin_aal2",
        rpc_headers, {}, expected={200}
    )
    if aal1_result is not False:
        fail(f"Admin at AAL1 unexpectedly passed is_admin_aal2: {aal1_result!r}")
    print("PASS: real AAL1 admin session is not treated as MFA-verified")

    # Enrol and verify a real local TOTP factor, then inspect the signed JWT assurance claim.
    _, enrolled, _ = request(
        "POST", f"{api}/auth/v1/factors",
        {**anon_headers, "Authorization": f"Bearer {users['admin']['token']}"},
        {"factor_type": "totp", "friendly_name": "TIMOVO disposable CI"},
        expected={200, 201}
    )
    factor_id = enrolled.get("id")
    secret = (enrolled.get("totp") or {}).get("secret")
    if not factor_id or not secret:
        fail("GoTrue TOTP enrollment did not return factor ID and secret")
    _, challenge, _ = request(
        "POST", f"{api}/auth/v1/factors/{factor_id}/challenge",
        {**anon_headers, "Authorization": f"Bearer {users['admin']['token']}"},
        {}, expected={200, 201}
    )
    challenge_id = challenge.get("id")
    if not challenge_id:
        fail("GoTrue TOTP challenge did not return challenge ID")
    _, verified, _ = request(
        "POST", f"{api}/auth/v1/factors/{factor_id}/verify",
        {**anon_headers, "Authorization": f"Bearer {users['admin']['token']}"},
        {"challenge_id": challenge_id, "code": totp(secret)},
        expected={200}
    )
    aal2_token = verified.get("access_token")
    if not aal2_token:
        fail("GoTrue TOTP verification did not return an elevated session")
    try:
        claims = json.loads(base64.urlsafe_b64decode(aal2_token.split(".")[1] + "==="))
    except Exception:
        fail("Could not decode the local MFA JWT claims")
    if claims.get("aal") != "aal2":
        fail(f"TOTP verification did not elevate JWT to aal2: {claims.get('aal')!r}")
    request(
        "POST", f"{api}/rest/v1/rpc/assert_admin_mfa",
        {**anon_headers, "Authorization": f"Bearer {aal2_token}"},
        {}, expected={200}
    )
    print("PASS: GoTrue TOTP enrollment/challenge/verification issued AAL2 and production MFA guard accepted it")

    # Support Centre regression: synthetic users only; no hosted customer data.
    def support_rpc(name, token=None, payload=None, expected=None):
        headers = {"apikey": anon}
        if token:
            headers["Authorization"] = f"Bearer {token}"
        return request("POST", f"{api}/rest/v1/rpc/{name}", headers, payload or {}, expected=expected)

    support_rpc("customer_open_support_case", payload={
        "p_booking_id": None, "p_category": "other", "p_subject": "Anonymous test",
        "p_message": "Anonymous message test"
    }, expected={400, 401, 403})
    support_rpc("customer_list_support_cases", expected={400, 401, 403})
    support_rpc("customer_send_support_message", payload={
        "p_case_id": str(uuid.uuid4()), "p_message": "Anonymous reply"
    }, expected={400, 401, 403})

    _, support_case, _ = support_rpc("customer_open_support_case", users["other"]["token"], {
        "p_booking_id": booking_id, "p_category": "partnership",
        "p_subject": "Partnership enquiry", "p_message": "Please explain partnership options."
    }, expected={200})
    case_id = support_case.get("case_id")
    if not case_id or support_case.get("status") != "open":
        fail("Passenger could not open an owned-booking support case")
    _, own_cases, _ = support_rpc("customer_list_support_cases", users["other"]["token"], expected={200})
    if not isinstance(own_cases, list) or not any(c.get("id") == case_id for c in own_cases):
        fail("Customer could not list its own support case")
    _, other_cases, _ = support_rpc("customer_list_support_cases", users["observer"]["token"], expected={200})
    if any(c.get("id") == case_id for c in other_cases):
        fail("Customer B could list Customer A's support case")
    _, direct_case_read, _ = rest("GET", "support_cases", users["observer"]["token"],
        query=f"id=eq.{case_id}&select=id", expected={200})
    if direct_case_read != []:
        fail("RLS exposed another customer's support case")
    _, direct_message_read, _ = rest("GET", "support_case_messages", users["observer"]["token"],
        query=f"case_id=eq.{case_id}&select=id", expected={200})
    if direct_message_read != []:
        fail("RLS exposed another customer's support messages")
    support_rpc("customer_send_support_message", users["observer"]["token"], {
        "p_case_id": case_id, "p_message": "Unauthorized cross-customer reply"
    }, expected={400, 403})
    support_rpc("customer_open_support_case", users["observer"]["token"], {
        "p_booking_id": booking_id, "p_category": "trip",
        "p_subject": "Wrong booking", "p_message": "This booking belongs to someone else."
    }, expected={400, 403})
    for category, subject, message in (
        ("invalid", "Valid subject", "A sufficiently long message."),
        ("other", "tiny", "A sufficiently long message."),
        ("other", "Valid subject", "short"),
    ):
        support_rpc("customer_open_support_case", users["other"]["token"], {
            "p_booking_id": None, "p_category": category, "p_subject": subject,
            "p_message": message
        }, expected={400, 403})
    support_rpc("customer_send_support_message", users["other"]["token"], {
        "p_case_id": case_id, "p_message": "x" * 3001
    }, expected={400, 403})
    _, customer_reply, _ = support_rpc("customer_send_support_message", users["other"]["token"], {
        "p_case_id": case_id, "p_message": "Additional details for the support team."
    }, expected={200})
    if customer_reply.get("status") != "sent":
        fail("Valid customer support reply was not accepted")
    _, case_messages, _ = rest("GET", "support_case_messages", users["other"]["token"],
        query=f"case_id=eq.{case_id}&select=id,sender_id,body", expected={200})
    if not isinstance(case_messages, list) or len(case_messages) < 2:
        fail("Customer could not read its own support conversation")

    support_rpc("admin_list_support_cases", users["admin"]["token"], {"p_limit": 50}, expected={400, 401, 403})
    support_rpc("admin_reply_support_case", users["admin"]["token"], {
        "p_case_id": case_id, "p_message": "AAL1 must not reply.", "p_status": "in_progress"
    }, expected={400, 401, 403})

    # MFA does not grant administrator privileges by itself.
    _, observer_enrolled, _ = request("POST", f"{api}/auth/v1/factors",
        {**anon_headers, "Authorization": f"Bearer {users['observer']['token']}"},
        {"factor_type": "totp", "friendly_name": "TIMOVO non-admin disposable CI"},
        expected={200, 201})
    observer_factor = observer_enrolled.get("id")
    observer_secret = (observer_enrolled.get("totp") or {}).get("secret")
    if not observer_factor or not observer_secret:
        fail("Could not enrol the synthetic non-admin TOTP factor")
    _, observer_challenge, _ = request("POST", f"{api}/auth/v1/factors/{observer_factor}/challenge",
        {**anon_headers, "Authorization": f"Bearer {users['observer']['token']}"},
        {}, expected={200, 201})
    _, observer_verified, _ = request("POST", f"{api}/auth/v1/factors/{observer_factor}/verify",
        {**anon_headers, "Authorization": f"Bearer {users['observer']['token']}"},
        {"challenge_id": observer_challenge.get("id"), "code": totp(observer_secret)}, expected={200})
    observer_aal2 = observer_verified.get("access_token")
    if not observer_aal2:
        fail("Non-admin TOTP verification did not return an elevated session")
    support_rpc("admin_list_support_cases", observer_aal2, {"p_limit": 50}, expected={400, 401, 403})
    support_rpc("admin_reply_support_case", observer_aal2, {
        "p_case_id": case_id, "p_message": "Non-admin must not reply.", "p_status": "in_progress"
    }, expected={400, 401, 403})

    _, admin_cases, _ = support_rpc("admin_list_support_cases", aal2_token, {"p_limit": 50}, expected={200})
    if not isinstance(admin_cases, list) or not any(c.get("id") == case_id for c in admin_cases):
        fail("AAL2 admin could not list the open synthetic support case")
    _, admin_reply, _ = support_rpc("admin_reply_support_case", aal2_token, {
        "p_case_id": case_id, "p_message": "TIMOVO support has reviewed your enquiry.",
        "p_status": "resolved"
    }, expected={200})
    if admin_reply.get("status") != "resolved":
        fail("AAL2 admin could not resolve the synthetic support case")
    support_rpc("customer_send_support_message", users["other"]["token"], {
        "p_case_id": case_id, "p_message": "This reply should be rejected after resolution."
    }, expected={400, 403})
    _, support_notice, _ = rest("GET", "notifications", users["other"]["token"],
        query="notification_type=eq.support_case_update&select=id,title", expected={200})
    if not isinstance(support_notice, list) or not support_notice:
        fail("Customer did not receive the support-case update notification")
    print("PASS: Support Centre auth, ownership, booking attachment, RLS privacy, validation, customer replies, admin MFA, notifications and resolved-case lock")

    # Verify private-bucket metadata, then seed one fake object with the local service key.
    bucket_query = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT CASE WHEN public = false THEN 'private' ELSE 'public' END "
         "FROM storage.buckets WHERE id='driver-documents'"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip()
    if bucket_query != "private":
        fail("driver-documents bucket is missing or not private in the disposable stack")

    object_path = f"{users['driver']['id']}/{run_tag}-proof.pdf"
    upload_url = f"{api}/storage/v1/object/driver-documents/{object_path}"
    fake_pdf = b"%PDF-1.4\n% TIMOVO disposable CI evidence\n1 0 obj<</Type/Catalog>>endobj\n%%EOF\n"
    request(
        "POST", upload_url,
        {**service_headers, "Content-Type": "application/pdf", "x-upsert": "false"},
        fake_pdf, expected={200}
    )

    def storage_read(token, expected_success, label):
        headers = {"apikey": anon}
        if token:
            headers["Authorization"] = f"Bearer {token}"
        code, _, _ = request("GET", upload_url, headers, expected=None)
        if expected_success and not (200 <= code < 300):
            fail(f"{label} could not read its permitted private object (HTTP {code})")
        if not expected_success and 200 <= code < 300:
            fail(f"{label} unexpectedly read another user's private object")

    storage_read(users["driver"]["token"], True, "Document owner")
    storage_read(users["other"]["token"], False, "Unrelated authenticated user")
    storage_read(users["admin"]["token"], False, "AAL1 administrator")
    storage_read(aal2_token, True, "AAL2 administrator")
    storage_read(None, False, "Anonymous user")
    print("PASS: private Storage object is readable by its owner and AAL2 admin only")

    # Remove the synthetic object and users from the local disposable stack.
    request(
        "DELETE", f"{api}/storage/v1/object/driver-documents",
        {**service_headers}, {"prefixes": [object_path]}, expected={200}
    )
    # Remove synthetic booking dependants before deleting Auth users.
    # The profiles.customer_id foreign key intentionally protects booking history.
    synthetic_ids = ", ".join(
        f"'{users[role]['id']}'" for role in ("admin", "driver", "other", "observer")
    )
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         f"DELETE FROM public.driver_offers WHERE booking_id IN "
         f"(SELECT id FROM public.bookings WHERE customer_id IN ({synthetic_ids}) "
         f"OR driver_id IN ({synthetic_ids})); "
         f"DELETE FROM public.bookings WHERE customer_id IN ({synthetic_ids}) "
         f"OR driver_id IN ({synthetic_ids});"],
        check=True, capture_output=True, text=True, timeout=20
    )
    for role in ("admin", "driver", "other", "observer"):
        request(
            "DELETE", f"{api}/auth/v1/admin/users/{users[role]['id']}",
            service_headers, expected={200, 204}
        )
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         f"DELETE FROM public.admin_users WHERE user_id='{admin_id}'"],
        check=True, capture_output=True, text=True, timeout=20
    )
    print("PASS: synthetic users and private test object cleaned up")


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as exc:
        # Show the database/API diagnostic while redacting credentials and tokens.
        detail = (exc.stderr or exc.stdout or "").strip()
        detail = re.sub(r"(?i)(service_role|anon|access_token|refresh_token|password|secret)(\\s*[=:]\\s*)[^\\s,;]+", r"\\1\\2[REDACTED]", detail)
        detail = re.sub(r"eyJ[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+", "[JWT REDACTED]", detail)
        fail(f"local integration command failed with exit code {exc.returncode}: {detail[-1200:]}")
