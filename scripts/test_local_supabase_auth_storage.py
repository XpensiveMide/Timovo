#!/usr/bin/env python3
"""Disposable local Supabase Auth, TOTP MFA, and private Storage integration test.

Creates only synthetic users and one fake PDF in the local CI Supabase stack.
Never points at the hosted TIMOVO project.
"""
import base64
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

    # Prove the Auth database trigger rejects signups while registration is disabled.
    disabled_state = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT registration_enabled::text FROM public.timovo_signup_policy_settings WHERE singleton=true"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip()
    if disabled_state != "false":
        fail("Disposable signup policy did not start fail-closed")
    disabled_status, disabled_body, _ = request(
        "POST", f"{api}/auth/v1/admin/users", {**service_headers}, {
            "email": f"disabled-{uuid.uuid4().hex[:12]}@timovo.invalid",
            "password": "T!movo-CI-" + uuid.uuid4().hex + "aA9",
            "email_confirm": True,
            "user_metadata": {"timovo_consent": {
                "age_confirmed": True, "terms_accepted": True,
                "terms_version": "ci-test-terms", "privacy_version": "ci-test-privacy",
                "marketing_opt_in": False
            }}
        }, expected={400, 422, 500}
    )
    if disabled_status not in (400, 422, 500):
        fail("Auth signup unexpectedly succeeded while registration was disabled")
    if disabled_status == 500 and not (
        isinstance(disabled_body, dict) and disabled_body.get("code") == "23514"
        and "registration is not enabled" in disabled_body.get("message", "").lower()
    ):
        fail("Disabled registration returned an unexpected server error instead of the expected database policy rejection")
    print("PASS: Auth database trigger blocks signup while registration is disabled")

    # Enable only synthetic CI signups with unmistakably test-only policy versions.
    # The migration defaults to registration disabled; production policy settings
    # and legal versions are never copied into or changed by this disposable stack.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "INSERT INTO public.timovo_signup_policy_settings "
         "(singleton, registration_enabled, terms_version, privacy_version) "
         "VALUES (true, true, 'ci-test-terms', 'ci-test-privacy') "
         "ON CONFLICT (singleton) DO UPDATE SET registration_enabled=true, "
         "terms_version='ci-test-terms', privacy_version='ci-test-privacy', "
         "updated_at=now()"],
        check=True, capture_output=True, text=True, timeout=20
    )

    policy_check = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT registration_enabled::text || ':' || terms_version || ':' || privacy_version "
         "FROM public.timovo_signup_policy_settings WHERE singleton=true"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip()
    if policy_check != "true:ci-test-terms:ci-test-privacy":
        fail("Disposable CI signup policy row was not enabled with the expected test-only versions")

    # Once enabled, reject missing consent and stale policy versions at the Auth boundary.
    for label, metadata in (
        ("missing-consent", {}),
        ("stale-policy", {"timovo_consent": {
            "age_confirmed": True, "terms_accepted": True,
            "terms_version": "old-terms", "privacy_version": "ci-test-privacy",
            "marketing_opt_in": False
        }}),
        ("missing-age-confirmation", {"timovo_consent": {
            "age_confirmed": False, "terms_accepted": True,
            "terms_version": "ci-test-terms", "privacy_version": "ci-test-privacy",
            "marketing_opt_in": False
        }}),
    ):
        rejected_status, rejected_body, _ = request(
            "POST", f"{api}/auth/v1/admin/users", {**service_headers}, {
                "email": f"{label}-{uuid.uuid4().hex[:12]}@timovo.invalid",
                "password": "T!movo-CI-" + uuid.uuid4().hex + "aA9",
                "email_confirm": True,
                "user_metadata": metadata,
            }, expected={400, 422, 500}
        )
        if rejected_status not in (400, 422, 500):
            fail(f"Auth signup unexpectedly accepted {label}")
        if rejected_status == 500 and not (
            isinstance(rejected_body, dict) and rejected_body.get("code") == "23514"
            and "consent" in rejected_body.get("message", "").lower()
        ):
            fail(f"{label} returned an unexpected server error instead of the expected database policy rejection")
    print("PASS: Auth database trigger rejects missing consent, stale policy versions and missing age confirmation")

    run_tag = uuid.uuid4().hex[:12]
    password = "T!movo-CI-" + uuid.uuid4().hex + "aA9"
    users = {}
    for role in ("admin", "driver", "other", "observer"):
        email = f"{role}-{run_tag}@timovo.invalid"
        _, created, _ = request(
            "POST", f"{api}/auth/v1/admin/users",
            {**service_headers}, {
                "email": email,
                "password": password,
                "email_confirm": True,
                "user_metadata": {
                    "timovo_consent": {
                        "age_confirmed": True,
                        "terms_accepted": True,
                        "terms_version": "ci-test-terms",
                        "privacy_version": "ci-test-privacy",
                        "marketing_opt_in": False,
                    }
                },
            },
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

    vehicle_payload = {
        "driver_id": driver_id, "vehicle_type": "car", "make": "Toyota",
        "model": "Corolla", "color": "Silver",
        "plate_number": f"CI-{run_tag[:8].upper()}"
    }
    _, vehicle_insert, _ = rest(
        "POST", "vehicles", users["driver"]["token"], vehicle_payload,
        expected={201}, prefer="return=representation"
    )
    if not isinstance(vehicle_insert, list) or len(vehicle_insert) != 1:
        fail("Driver could not register its own synthetic vehicle")
    vehicle_id = vehicle_insert[0].get("id")
    if not vehicle_id or vehicle_insert[0].get("verification_status") != "pending":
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

    # The fixture above bypassed booking lifecycle triggers only to seed an
    # already-accepted legacy-style trip. Add the safety row as an accepted
    # booking would have created it, then exercise the actual authenticated RPCs.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         f"INSERT INTO public.trip_security(booking_id) VALUES ('{booking_id}') ON CONFLICT DO NOTHING"],
        check=True, capture_output=True, text=True, timeout=20
    )
    passenger_headers = {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}"}
    driver_headers = {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"}
    _, pin_rows, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_get_pickup_pin",
        passenger_headers, {"p_booking_id": booking_id}, expected={200}
    )
    pin_row = pin_rows[0] if isinstance(pin_rows, list) and pin_rows else None
    pickup_pin = (pin_row or {}).get("pickup_pin")
    if not isinstance(pickup_pin, str) or not re.fullmatch(r"\d{6}", pickup_pin):
        fail("Passenger pickup PIN RPC did not return a six-digit code")
    _, hidden_pin_rows, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_get_pickup_pin",
        {"apikey": anon, "Authorization": f"Bearer {users['observer']['token']}"},
        {"p_booking_id": booking_id}, expected={400, 403}
    )
    _, driver_start_arrival, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_update_trip_status",
        driver_headers, {"p_booking_id": booking_id, "p_next_status": "arrived"}, expected={200}
    )
    _, blocked_start, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_update_trip_status",
        driver_headers, {"p_booking_id": booking_id, "p_next_status": "in_progress"}, expected={400}
    )
    wrong_pin = "999999" if pickup_pin != "999999" else "999998"
    for attempt in range(5):
        _, wrong_pin_result, _ = request(
            "POST", f"{api}/rest/v1/rpc/driver_verify_pickup_pin",
            driver_headers, {"p_booking_id": booking_id, "p_pickup_pin": wrong_pin}, expected={200}
        )
        if wrong_pin_result.get("verified") is not False:
            fail("Incorrect pickup PIN was not safely rejected")
        if attempt == 4 and not wrong_pin_result.get("locked_until"):
            fail("Five incorrect pickup PIN attempts did not trigger a lockout")
    _, locked_pin_result, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_verify_pickup_pin",
        driver_headers, {"p_booking_id": booking_id, "p_pickup_pin": pickup_pin}, expected={200}
    )
    if locked_pin_result.get("verified") is not False or not locked_pin_result.get("locked_until"):
        fail("Correct PIN was accepted during the temporary lockout")
    _, rotated_rows, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_get_pickup_pin",
        passenger_headers, {"p_booking_id": booking_id}, expected={200}
    )
    rotated_row = rotated_rows[0] if isinstance(rotated_rows, list) and rotated_rows else None
    rotated_pin = (rotated_row or {}).get("pickup_pin")
    if not isinstance(rotated_pin, str) or not re.fullmatch(r"\\d{6}", rotated_pin):
        fail("Passenger could not rotate the pickup PIN after a verification lockout")
    _, verified_pin, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_verify_pickup_pin",
        driver_headers, {"p_booking_id": booking_id, "p_pickup_pin": rotated_pin}, expected={200}
    )
    if verified_pin.get("verified") is not True:
        fail("Assigned driver could not verify the passenger's rotated pickup PIN")
    _, started_trip, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_update_trip_status",
        driver_headers, {"p_booking_id": booking_id, "p_next_status": "in_progress"}, expected={200}
    )
    if started_trip.get("status") != "in_progress":
        fail("Trip did not start after successful pickup PIN verification")
    _, direct_pin_hash, _ = rest(
        "GET", "trip_security", users["driver"]["token"],
        query=f"booking_id=eq.{booking_id}&select=pickup_pin_hash", expected={401, 403}
    )
    print("PASS: passenger-only pickup PIN, five-attempt lockout, passenger PIN rotation, assigned-driver verification and database-enforced trip-start gate")

    # Verify emergency contacts are private and cannot be self-marked as verified.
    contact_payload = {
        "user_id": users["other"]["id"], "contact_name": "Synthetic Emergency Contact",
        "phone_e164": "+2348012345678", "relationship": "Friend"
    }
    _, contact_insert, _ = rest(
        "POST", "trip_emergency_contacts", users["other"]["token"], contact_payload,
        expected={201}, prefer="return=representation"
    )
    if not isinstance(contact_insert, list) or len(contact_insert) != 1 or contact_insert[0].get("verification_status") != "unverified":
        fail("Emergency contact did not remain explicitly unverified")
    _, private_contacts, _ = rest(
        "GET", "trip_emergency_contacts", users["observer"]["token"],
        query="select=id,contact_name,phone_e164", expected={200}
    )
    if private_contacts != []:
        fail("Unrelated user could read a private emergency contact")
    _, forged_contact_verification, _ = rest(
        "PATCH", "trip_emergency_contacts", users["other"]["token"],
        {"verification_status": "verified"},
        query=f"id=eq.{contact_insert[0]['id']}&select=id,verification_status",
        expected={400, 401, 403}, prefer="return=representation"
    )
    for suffix in ("2","3"):
        rest(
            "POST", "trip_emergency_contacts", users["other"]["token"],
            {"user_id": users["other"]["id"], "contact_name": "Synthetic Contact " + suffix,
             "phone_e164": "+23480123456" + suffix + "0", "relationship": "Friend"},
            expected={201}, prefer="return=representation"
        )
    _, fourth_contact, _ = rest(
        "POST", "trip_emergency_contacts", users["other"]["token"],
        {"user_id": users["other"]["id"], "contact_name": "Fourth Synthetic Contact",
         "phone_e164": "+23480123456999", "relationship": "Friend"},
        expected={400}
    )
    print("PASS: emergency contacts are owner-private, capped at three and cannot be self-marked as verified")

    # Create, resolve and revoke a bearer share token. Public resolution must
    # return only the explicitly approved fields and no stable identity details.
    _, share_rows, _ = request(
        "POST", f"{api}/rest/v1/rpc/create_trip_share_link",
        passenger_headers, {"p_booking_id": booking_id, "p_valid_minutes": 60}, expected={200}
    )
    share_row = share_rows[0] if isinstance(share_rows, list) and share_rows else None
    share_token = (share_row or {}).get("share_token")
    if not isinstance(share_token, str) or not re.fullmatch(r"[a-f0-9]{64}", share_token):
        fail("Trip share RPC did not return a 256-bit hexadecimal token")
    _, public_share, _ = request(
        "POST", f"{api}/rest/v1/rpc/resolve_trip_share_link",
        anon_headers, {"p_share_token": share_token}, expected={200}
    )
    public_row = public_share[0] if isinstance(public_share, list) and public_share else None
    expected_share_fields = {"trip_status","city","approximate_latitude","approximate_longitude","location_updated_at","expires_at"}
    if not public_row or set(public_row) != expected_share_fields or public_row.get("trip_status") != "in_progress":
        fail("Public trip-share resolution exposed an unexpected payload or did not resolve the active trip")
    _, revoked, _ = request(
        "POST", f"{api}/rest/v1/rpc/revoke_trip_share_link",
        passenger_headers, {"p_share_token": share_token}, expected={200}
    )
    if revoked is not True:
        fail("Trip-share creator could not revoke its own link")
    _, after_revoke, _ = request(
        "POST", f"{api}/rest/v1/rpc/resolve_trip_share_link",
        anon_headers, {"p_share_token": share_token}, expected={200}
    )
    if after_revoke != []:
        fail("Revoked trip-share link remained publicly resolvable")
    print("PASS: expiring trip-share token, privacy-limited public payload and creator revocation")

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
    _, aal2_result, _ = request(
        "POST", f"{api}/rest/v1/rpc/is_admin_aal2",
        {**anon_headers, "Authorization": f"Bearer {aal2_token}"},
        {}, expected={200}
    )
    if aal2_result is not True:
        fail(f"Real AAL2 admin session failed is_admin_aal2: {aal2_result!r}")
    print("PASS: GoTrue TOTP enrollment/challenge/verification issued AAL2 and admin RPC accepted it")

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
        # Never print captured stdout/stderr: local Supabase CLI output may contain keys.
        fail(f"local integration command failed with exit code {exc.returncode}")
