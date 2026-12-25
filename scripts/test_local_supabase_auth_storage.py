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
    parcel_booking_id = None
    parcel_evidence_path = None
    for role in ("admin", "driver", "other", "observer", "session"):
        email = f"{role}-{run_tag}@timovo.invalid"
        try:
            _, created, _ = request(
                "POST", f"{api}/auth/v1/admin/users",
                {**service_headers}, {"email": email, "password": password, "email_confirm": True,
                 "user_metadata": {"full_name": f"TIMOVO CI {role}", "phone": f"+234800{run_tag[:7]}"}},
                expected={200, 201}
            )
        except SystemExit as exc:
            # GoTrue masks auth.users trigger failures as a generic 500. Capture
            # only the disposable local Auth container logs so CI shows the
            # actual Postgres trigger/constraint error without exposing secrets.
            names = subprocess.run(
                ["docker", "ps", "--format", "{{.Names}}"],
                capture_output=True, text=True, timeout=10
            ).stdout.splitlines()
            auth_logs = []
            for name in names:
                if "auth" in name.lower():
                    result = subprocess.run(
                        ["docker", "logs", "--tail", "100", name],
                        capture_output=True, text=True, timeout=10
                    )
                    auth_logs.append((result.stdout + result.stderr)[-7000:])
            diagnostic = "\\n".join(auth_logs)
            diagnostic = re.sub(r"(?i)(service_role|anon|access_token|refresh_token|password|secret)(\\s*[=:]\\s*)[^\\s,;]+", r"\\1\\2[REDACTED]", diagnostic)
            diagnostic = re.sub(r"eyJ[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+", "[JWT REDACTED]", diagnostic)
            fail(f"Auth user creation failed for synthetic role {role}; {exc}; local Auth diagnostics: {diagnostic[-7000:]}")
        user_id = (created.get("user") or created).get("id")
        if not user_id:
            fail(f"Auth did not return the synthetic {role} user ID")
        _, session, _ = request(
            "POST", f"{api}/auth/v1/token?grant_type=password",
            anon_headers, {"email": email, "password": password}, expected={200}
        )
        if not session.get("access_token"):
            fail(f"Password sign-in did not return a token for {role}")
        users[role] = {"id": user_id, "token": session["access_token"], "refresh_token": session.get("refresh_token")}
    print("PASS: local GoTrue created four synthetic users, matching profiles, and password sign-in succeeded")

    # Exercise actual profile and driver/vehicle ownership policies with local sessions.
    def rest(method, table, token, body=None, query="", expected=None, prefer=None):
        headers = {"apikey": anon, "Authorization": f"Bearer {token}"}
        if prefer:
            headers["Prefer"] = prefer
        url = f"{api}/rest/v1/{table}" + (f"?{query}" if query else "")
        return request(method, url, headers, body, expected=expected)

    # Prove that a second real GoTrue login revokes the first session while
    # preserving the new session, and that old access JWTs are blocked by RLS.
    session_email = f"session-{run_tag}@timovo.invalid"
    old_session = users["session"]
    _, replacement_session, _ = request(
        "POST", f"{api}/auth/v1/token?grant_type=password",
        anon_headers, {"email": session_email, "password": password}, expected={200}
    )
    replacement_token = replacement_session.get("access_token")
    if not replacement_token:
        fail("Second GoTrue login did not return a replacement session")
    request(
        "POST", f"{api}/auth/v1/logout?scope=others",
        {**anon_headers, "Authorization": f"Bearer {replacement_token}"},
        expected={200, 204}
    )
    _, old_session_valid, _ = request(
        "POST", f"{api}/rest/v1/rpc/timovo_validate_active_session",
        {**anon_headers, "Authorization": f"Bearer {old_session['token']}"},
        {}, expected={200}
    )
    _, replacement_session_valid, _ = request(
        "POST", f"{api}/rest/v1/rpc/timovo_validate_active_session",
        {**anon_headers, "Authorization": f"Bearer {replacement_token}"},
        {}, expected={200}
    )
    if old_session_valid is not False or replacement_session_valid is not True:
        fail("GoTrue signOut(scope=others) did not leave only the replacement session active")
    if old_session.get("refresh_token"):
        request(
            "POST", f"{api}/auth/v1/token?grant_type=refresh_token",
            anon_headers, {"refresh_token": old_session["refresh_token"]},
            expected={400, 401}
        )
    _, old_profile, _ = rest(
        "GET", "profiles", old_session["token"],
        query=f"id=eq.{old_session['id']}&select=id", expected={200}
    )
    if old_profile != []:
        fail("Superseded access JWT could still read its protected profile")
    _, replacement_profile, _ = rest(
        "GET", "profiles", replacement_token,
        query=f"id=eq.{old_session['id']}&select=id", expected={200}
    )
    if not isinstance(replacement_profile, list) or len(replacement_profile) != 1:
        fail("Replacement session could not read its own protected profile")
    users["session"]["token"] = replacement_token
    print("PASS: real GoTrue second login revokes the first refresh session; old JWT is blocked and replacement session remains usable")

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
    # Exercise the same complete profile payload used by the website, including
    # a real public-bucket object URL, phone number and name across a fresh read.
    avatar_bucket = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT CASE WHEN public THEN 'public' ELSE 'private' END "
         "FROM storage.buckets WHERE id='profile-photos'"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip()
    if avatar_bucket != "public":
        fail("profile-photos bucket is missing or not public in the disposable stack")
    profile_avatar_path = f"{driver_id}/{run_tag}-profile.webp"
    profile_avatar_url = f"{api}/storage/v1/object/public/profile-photos/{profile_avatar_path}"
    fake_webp = b"RIFF\x04\x00\x00\x00WEBP"
    request(
        "POST", f"{api}/storage/v1/object/profile-photos/{profile_avatar_path}",
        {**service_headers, "Content-Type": "image/webp", "x-upsert": "false"},
        fake_webp, expected={200}
    )
    # Mirror the website's first write exactly: photo upload is persisted
    # independently before the user presses the separate Save profile button.
    _, avatar_only_update, _ = rest(
        "PATCH", "profiles", users["driver"]["token"],
        {"avatar_url": profile_avatar_url},
        query=f"id=eq.{driver_id}&select=id,avatar_url",
        expected={200}, prefer="return=representation"
    )
    if (not isinstance(avatar_only_update, list) or len(avatar_only_update) != 1
        or avatar_only_update[0].get("avatar_url") != profile_avatar_url):
        fail("Uploaded avatar URL could not be persisted independently before profile-details save")
    _, avatar_only_readback, _ = rest(
        "GET", "profiles", users["driver"]["token"],
        query=f"id=eq.{driver_id}&select=id,avatar_url", expected={200}
    )
    if (not isinstance(avatar_only_readback, list) or len(avatar_only_readback) != 1
        or avatar_only_readback[0].get("avatar_url") != profile_avatar_url):
        fail("Avatar URL did not survive a fresh read before profile-details save")
    print("PASS: uploaded avatar URL persists independently before the separate profile-details save")
    profile_phone = "+234809" + str(int(run_tag, 16))[:7]
    _, updated_profile, _ = rest(
        "PATCH", "profiles", users["driver"]["token"],
        {"full_name": "TIMOVO Synthetic Driver", "phone": profile_phone,
         "avatar_url": profile_avatar_url},
        query=f"id=eq.{driver_id}&select=id,full_name,phone,avatar_url",
        expected={200}, prefer="return=representation"
    )
    if not isinstance(updated_profile, list) or len(updated_profile) != 1:
        fail("Driver could not update its own profile details and avatar")
    _, persisted_profile, _ = rest(
        "GET", "profiles", users["driver"]["token"],
        query=f"id=eq.{driver_id}&select=id,full_name,phone,avatar_url", expected={200}
    )
    if (not isinstance(persisted_profile, list) or len(persisted_profile) != 1
        or persisted_profile[0].get("full_name") != "TIMOVO Synthetic Driver"
        or persisted_profile[0].get("phone") != profile_phone
        or persisted_profile[0].get("avatar_url") != profile_avatar_url):
        fail("Name, phone or avatar URL did not persist after a fresh authenticated read")
    _, public_avatar_bytes, _ = request(
        "GET", profile_avatar_url, {"apikey": anon}, expected={200}
    )
    if public_avatar_bytes != fake_webp:
        fail("Saved profile avatar object could not be fetched from the public profile-photos bucket")
    print("PASS: profile name, phone and uploaded avatar persist across a fresh read; public avatar object is accessible")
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

    # A driver with no vehicle must explicitly record a legitimate access
    # arrangement before registering one. Use the same owner-authenticated RPC
    # as the product UI; do not bypass the trigger or RLS in this test.
    _, arrangement_result, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_set_vehicle_arrangement",
        {**anon_headers, "Authorization": f"Bearer {users['driver']['token']}"},
        {"p_arrangement": "own_vehicle"}, expected={200}
    )
    if not isinstance(arrangement_result, dict) or arrangement_result.get("vehicle_arrangement") != "own_vehicle":
        fail(f"Driver could not save its own-vehicle arrangement before registration: {arrangement_result!r}")
    _, arrangement_readback, _ = rest(
        "GET", "drivers", users["driver"]["token"],
        query=f"id=eq.{driver_id}&select=id,vehicle_arrangement", expected={200}
    )
    if (not isinstance(arrangement_readback, list) or len(arrangement_readback) != 1
        or arrangement_readback[0].get("vehicle_arrangement") != "own_vehicle"):
        fail("Own-vehicle arrangement did not persist for the authenticated driver")
    print("PASS: driver records and reloads a valid vehicle-access arrangement before vehicle registration")

    # Diagnose the exact INSERT policy inputs under the driver's real JWT claims.
    driver_claims = json.loads(base64.urlsafe_b64decode(users["driver"]["token"].split(".")[1] + "==="))
    claims_json = json.dumps({
        "sub": driver_id, "role": "authenticated",
        "session_id": driver_claims.get("session_id"), "aal": driver_claims.get("aal", "aal1")
    }).replace("'", "''")
    diagnostic_sql = (
        "BEGIN; "
        "SET LOCAL ROLE authenticated; "
        "SET LOCAL request.jwt.claims = '" + claims_json + "'; "
        "SELECT 'vehicle_insert_diagnostic' AS check_name, "
        "private.timovo_session_is_active() AS session_active, "
        "auth.uid() AS auth_user, "
        "EXISTS (SELECT 1 FROM public.drivers WHERE id = auth.uid()) AS own_driver_visible, "
        "EXISTS (SELECT 1 FROM public.admin_users WHERE user_id = auth.uid()) AS is_admin, "
        "auth.uid() = '" + driver_id + "'::uuid AS driver_id_matches, "
        "has_table_privilege('authenticated','public.vehicles','INSERT') AS can_insert, "
        "pg_catalog.row_security_active('public.vehicles'::regclass) AS rls_active; "
        "SELECT policyname, permissive, cmd, roles, qual, with_check "
        "FROM pg_policies WHERE schemaname='public' AND tablename='vehicles' ORDER BY policyname; "
        "DO $vehicle_diag$ "
        "DECLARE v_state text; v_message text; "
        "BEGIN "
        "  BEGIN "
        "    INSERT INTO public.vehicles(driver_id,vehicle_type,make,model,color,plate_number) "
        "    VALUES ('" + driver_id + "'::uuid,'car','Toyota','Corolla','Silver','CI-DIAG-" + run_tag[:6].upper() + "'); "
        "    RAISE NOTICE 'DIRECT_VEHICLE_INSERT=PASS'; "
        "  EXCEPTION WHEN OTHERS THEN "
        "    GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE, v_message = MESSAGE_TEXT; "
        "    RAISE NOTICE 'DIRECT_VEHICLE_INSERT=FAIL SQLSTATE=% MESSAGE=%', v_state, v_message; "
        "  END; "
        "END "
        " $vehicle_diag$; "
        "ROLLBACK;"
    )
    diagnostic = subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", diagnostic_sql],
        check=True, capture_output=True, text=True, timeout=20
    )
    print("VEHICLE INSERT POLICY DIAGNOSTIC:\\n" + diagnostic.stdout.strip() + "\\n" + diagnostic.stderr.strip())

    vehicle_payload = {
        "driver_id": driver_id, "vehicle_type": "car", "make": "Toyota",
        "model": "Corolla", "color": "Silver",
        "plate_number": f"CI-{run_tag[:8].upper()}"
    }
    _, vehicle_insert, _ = rest(
        "POST", "vehicles", users["driver"]["token"], vehicle_payload,
        expected={201}, prefer="return=minimal"
    )
    # Separate INSERT authorization from PostgREST's implicit SELECT needed
    # by return=representation; then verify the created row via owner SELECT.
    _, own_vehicle, _ = rest(
        "GET", "vehicles", users["driver"]["token"],
        query=f"plate_number=eq.{urllib.parse.quote(vehicle_payload['plate_number'])}&select=id,verification_status",
        expected={200}
    )
    if not isinstance(own_vehicle, list) or len(own_vehicle) != 1:
        fail("Driver could not read back its own newly registered vehicle")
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
    # Mark only this disposable CI city/service pair ready with two distinct
    # synthetic administrators. The fixture mirrors the new dual-control gate;
    # it never touches live TIMOVO compliance rows or real administrator accounts.
    compliance_submitter_id = str(uuid.UUID(users["admin"]["id"]))
    compliance_verifier_id = str(uuid.UUID(users["session"]["id"]))
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "INSERT INTO public.admin_users (user_id) VALUES "
         f"('{compliance_submitter_id}'),('{compliance_verifier_id}') "
         "ON CONFLICT DO NOTHING"],
        check=True, capture_output=True, text=True, timeout=20
    )
    compliance_checks = {
        key: {
            "status": "approved",
            "note": "Synthetic CI fixture only; not a real-world approval."
        }
        for key in (
            "legal_authority", "local_permits", "insurance_liability",
            "driver_verification", "vehicle_roadworthiness", "safety_plan",
            "emergency_response", "customer_support"
        )
    }
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "INSERT INTO public.service_area_compliance "
         "(service_city_id,service_mode,checks,notes,updated_by) "
         "SELECT id,'car_ride',"
         f"'{json.dumps(compliance_checks).replace(chr(39), chr(39)+chr(39))}'::jsonb,"
         "'Synthetic CI fixture only; not a real-world approval.',"
         f"'{compliance_submitter_id}'::uuid "
         "FROM public.service_cities WHERE city='Igbara-Odo' AND state='Ekiti' "
         "AND country='Nigeria' "
         "ON CONFLICT (service_city_id,service_mode) DO UPDATE "
         "SET checks=excluded.checks,notes=excluded.notes,updated_by=excluded.updated_by,updated_at=now(); "
         "UPDATE public.service_area_compliance SET verified_by="
         f"'{compliance_verifier_id}'::uuid,verified_at=now() "
         "WHERE service_mode='car_ride' AND service_city_id=("
         "SELECT id FROM public.service_cities WHERE city='Igbara-Odo' AND state='Ekiti' AND country='Nigeria');"],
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

    # The product policy is one final fare set by the driver; legacy
    # counteroffer RPCs must remain unavailable even though compatibility
    # columns/functions still exist in the restored production schema.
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
         f"('{driver_id}','identity','{driver_id}/ci-identity.pdf','approved',NULL), "
         f"('{driver_id}','drivers_license','{driver_id}/ci-license.pdf','approved',CURRENT_DATE + 365); "
         "ALTER TABLE public.driver_verification_documents ENABLE TRIGGER USER; "
         "ALTER TABLE public.vehicle_verification_documents DISABLE TRIGGER USER; "
         f"INSERT INTO public.vehicle_verification_documents "
         f"(vehicle_id,driver_id,document_type,object_path,review_status,valid_until) VALUES "
         f"('{vehicle_id}','{driver_id}','vehicle_registration','{driver_id}/{vehicle_id}/ci-registration.pdf','approved',NULL), "
         f"('{vehicle_id}','{driver_id}','insurance','{driver_id}/{vehicle_id}/ci-insurance.pdf','approved',CURRENT_DATE + 365); "
         "ALTER TABLE public.vehicle_verification_documents ENABLE TRIGGER USER; "
         f"INSERT INTO public.driver_presence(driver_id,latitude,longitude,updated_at) "
         f"VALUES ('{driver_id}',7.51,5.06,now()) "
         "ON CONFLICT (driver_id) DO UPDATE SET latitude=excluded.latitude,longitude=excluded.longitude,updated_at=now(); "
         "COMMIT;"],
        check=True, capture_output=True, text=True, timeout=20
    )
    _, final_fare_offer, _ = request(
        "POST", f"{api}/rest/v1/rpc/driver_submit_fare_offer",
        {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"},
        {"p_booking_id": booking_id, "p_offered_fare": 1500,
         "p_minimum_fare": 1500, "p_vehicle_id": vehicle_id}, expected={200}
    )
    if not isinstance(final_fare_offer, str):
        fail("Approved driver could not submit one final fare quote")
    for rpc_name, role, payload in (
        ("customer_counter_driver_offer", "other", {"p_offer_id": final_fare_offer, "p_counter_fare": 1100}),
        ("driver_counter_customer_offer", "driver", {"p_offer_id": final_fare_offer, "p_counter_fare": 1400}),
        ("driver_respond_to_counteroffer", "driver", {"p_offer_id": final_fare_offer, "p_accept": False}),
        ("customer_decline_driver_counteroffer", "other", {"p_offer_id": final_fare_offer}),
    ):
        request(
            "POST", f"{api}/rest/v1/rpc/{rpc_name}",
            {"apikey": anon, "Authorization": f"Bearer {users[role]['token']}"},
            payload, expected={400, 401, 403, 404}
        )
    _, unchanged_offer, _ = rest(
        "GET", "driver_offers", users["other"]["token"],
        query=f"id=eq.{final_fare_offer}&select=id,status,offered_fare,negotiation_enabled,negotiation_status,passenger_counter_fare,driver_counter_fare",
        expected={200}
    )
    if not isinstance(unchanged_offer, list) or len(unchanged_offer) != 1:
        fail("Passenger could not read its driver's final fare quote")
    final_quote = unchanged_offer[0]
    if (final_quote.get("status") != "pending" or float(final_quote.get("offered_fare", 0)) != 1500
        or final_quote.get("negotiation_enabled") is not False
        or final_quote.get("negotiation_status") != "none"
        or final_quote.get("passenger_counter_fare") is not None
        or final_quote.get("driver_counter_fare") is not None):
        fail("Legacy counteroffer attempt changed the driver's final fare quote")
    print("PASS: driver submits one final fare; all legacy counteroffer RPCs are blocked; offer remains unchanged at the exact driver quote")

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
         "p_minimum_fare": 2000, "p_vehicle_id": vehicle_id}, expected={200}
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

    # Race two passenger acceptance requests against the same final driver-set
    # fare. The booking-row lock must serialize duplicate acceptance attempts.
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
         "p_minimum_fare": 2000, "p_vehicle_id": vehicle_id}, expected={200}
    )
    if not isinstance(race_offer_id, str):
        fail("Driver could not submit the concurrent-acceptance offer")
    def race_accept(_):
        return request(
            "POST", f"{api}/rest/v1/rpc/customer_accept_driver_offer",
            {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}"},
            {"p_offer_id": race_offer_id}
        )
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        race_results = list(pool.map(race_accept, (0, 1)))
    winners = [(status, payload) for status, payload, _ in race_results if 200 <= status < 300]
    losers = [(status, payload) for status, payload, _ in race_results if status >= 400]
    if len(winners) != 1 or len(losers) != 1:
        fail(f"Concurrent duplicate passenger acceptance did not produce exactly one winner (HTTP statuses {[r[0] for r in race_results]})")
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
    print("PASS: concurrent duplicate passenger acceptance is serialized; exactly one request wins and booking/offer agree")
    # Release the synthetic driver's active-trip slot so later independent
    # location tests can seed their own accepted booking without colliding
    # with the partial unique index on active trips.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "BEGIN; ALTER TABLE public.bookings DISABLE TRIGGER USER; "
         f"UPDATE public.bookings SET status='completed' WHERE id='{race_booking_id}'; "
         "ALTER TABLE public.bookings ENABLE TRIGGER USER; COMMIT;"],
        check=True, capture_output=True, text=True, timeout=20
    )

    # Exercise the real live-location write trigger and passenger/driver RLS in the
    # disposable local stack. Bypass only the booking/driver lifecycle triggers while
    # seeding an already-approved synthetic driver and an accepted assigned trip.
    location_seed_sql = f"""
    BEGIN;
    ALTER TABLE public.drivers DISABLE TRIGGER USER;
    UPDATE public.drivers SET verification_status='approved' WHERE id='{driver_id}';
    ALTER TABLE public.drivers ENABLE TRIGGER USER;
    ALTER TABLE public.bookings DISABLE TRIGGER USER;
    UPDATE public.bookings SET driver_id='{driver_id}', status='accepted' WHERE id='{race_booking_id}';
    ALTER TABLE public.bookings ENABLE TRIGGER USER;
    COMMIT;
    """
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", location_seed_sql],
        check=True, capture_output=True, text=True, timeout=20
    )
    # Exercise two-way passenger/driver messaging on the accepted synthetic booking.
    # Only the assigned participants may read or send while the trip is active.
    passenger_message = {
        "booking_id": race_booking_id, "sender_id": passenger_id,
        "body": "TIMOVO CI passenger message"
    }
    _, passenger_message_insert, _ = rest(
        "POST", "trip_messages", users["other"]["token"], passenger_message,
        expected={201}, prefer="return=representation"
    )
    if not isinstance(passenger_message_insert, list) or len(passenger_message_insert) != 1:
        fail("Passenger could not send a message on its accepted trip")
    _, driver_reads_passenger_message, _ = rest(
        "GET", "trip_messages", users["driver"]["token"],
        query=f"booking_id=eq.{race_booking_id}&select=sender_id,body",
        expected={200}
    )
    if (not isinstance(driver_reads_passenger_message, list)
        or not any(row.get("body") == passenger_message["body"] and row.get("sender_id") == passenger_id
                   for row in driver_reads_passenger_message)):
        fail("Assigned driver could not read the passenger's trip message")
    driver_message = {
        "booking_id": race_booking_id, "sender_id": driver_id,
        "body": "TIMOVO CI driver reply"
    }
    _, driver_message_insert, _ = rest(
        "POST", "trip_messages", users["driver"]["token"], driver_message,
        expected={201}, prefer="return=representation"
    )
    if not isinstance(driver_message_insert, list) or len(driver_message_insert) != 1:
        fail("Assigned driver could not reply to the passenger")
    _, passenger_reads_reply, _ = rest(
        "GET", "trip_messages", users["other"]["token"],
        query=f"booking_id=eq.{race_booking_id}&select=sender_id,body",
        expected={200}
    )
    if (not isinstance(passenger_reads_reply, list)
        or not any(row.get("body") == driver_message["body"] and row.get("sender_id") == driver_id
                   for row in passenger_reads_reply)):
        fail("Passenger could not read the assigned driver's reply")
    _, observer_messages, _ = rest(
        "GET", "trip_messages", users["observer"]["token"],
        query=f"booking_id=eq.{race_booking_id}&select=id", expected={200}
    )
    if observer_messages != []:
        fail("Unrelated user could read private passenger/driver trip messages")
    _, observer_send, _ = rest(
        "POST", "trip_messages", users["observer"]["token"],
        {**passenger_message, "sender_id": users["observer"]["id"], "body": "forged"},
        expected={400, 401, 403}
    )
    print("PASS: passenger and driver can exchange trip messages; unrelated users cannot read or send")

    location_payload = {
        "booking_id": race_booking_id, "driver_id": driver_id,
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
        query=f"booking_id=eq.{race_booking_id}&select=booking_id,latitude,longitude",
        expected={200}
    )
    if not isinstance(passenger_location, list) or len(passenger_location) != 1:
        fail("Passenger could not read the assigned driver's live location")
    _, private_location, _ = rest(
        "GET", "driver_locations", users["observer"]["token"],
        query=f"booking_id=eq.{race_booking_id}&select=booking_id",
        expected={200}
    )
    if private_location != []:
        fail("Unrelated user could read an assigned driver's live location")
    _, forged_location, _ = rest(
        "POST", "driver_locations", users["observer"]["token"],
        location_payload, expected={400, 401, 403}
    )
    # The production trigger enforces a three-second per-trip write interval.
    time.sleep(3.1)
    _, updated_location, _ = rest(
        "PATCH", "driver_locations", users["driver"]["token"],
        {"latitude": 7.51},
        query=f"booking_id=eq.{race_booking_id}&select=booking_id,latitude",
        expected={200}, prefer="return=representation"
    )
    if not isinstance(updated_location, list) or len(updated_location) != 1:
        fail("Driver could not update its own active-trip location")
    for trip_status in ("accepted", "arrived", "in_progress"):
        subprocess.run(
            ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
             "BEGIN; ALTER TABLE public.bookings DISABLE TRIGGER USER; "
             f"UPDATE public.bookings SET status='{trip_status}' WHERE id='{race_booking_id}'; "
             "ALTER TABLE public.bookings ENABLE TRIGGER USER; COMMIT;"],
            check=True, capture_output=True, text=True, timeout=20
        )
        _, visible_location, _ = rest(
            "GET", "driver_locations", users["other"]["token"],
            query=f"booking_id=eq.{race_booking_id}&select=booking_id",
            expected={200}
        )
        if not isinstance(visible_location, list) or len(visible_location) != 1:
            fail(f"Passenger lost access to the driver's live location during {trip_status}")
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "BEGIN; ALTER TABLE public.bookings DISABLE TRIGGER USER; "
         f"UPDATE public.bookings SET status='completed' WHERE id='{race_booking_id}'; "
         "ALTER TABLE public.bookings ENABLE TRIGGER USER; COMMIT;"],
        check=True, capture_output=True, text=True, timeout=20
    )
    _, completed_location, _ = rest(
        "GET", "driver_locations", users["other"]["token"],
        query=f"booking_id=eq.{race_booking_id}&select=booking_id",
        expected={200}
    )
    if completed_location != []:
        fail("Passenger could still read live location after the trip completed")
    _, completed_trip_message, _ = rest(
        "POST", "trip_messages", users["other"]["token"],
        {"booking_id": race_booking_id, "sender_id": passenger_id,
         "body": "must be rejected after trip completion"},
        expected={400, 401, 403}
    )
    print("PASS: trip messaging is blocked after the booking leaves active trip states")
    rest(
        "DELETE", "driver_locations", users["driver"]["token"],
        query=f"booking_id=eq.{race_booking_id}", expected={200, 204}
    )
    print("PASS: approved driver location sharing, assigned-passenger privacy, active-trip visibility and stop-sharing RLS")

    # Add only the synthetic admin to the allow-list; no production identities/data exist here.
    admin_id = str(uuid.UUID(users["admin"]["id"]))
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         f"INSERT INTO public.admin_users (user_id) VALUES ('{admin_id}') ON CONFLICT DO NOTHING"],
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
        {**anon_headers, "Authorization": f"Bearer {users['driver']['token']}", "Content-Type": "application/pdf", "x-upsert": "false"},
        fake_pdf, expected={200}
    )

    # Diagnose only the synthetic object's metadata and the captured policy text
    # when the owner-read contract is exercised; never dump object contents.
    storage_diag = subprocess.run(
        ["psql", db_url, "-X", "-A", "-F", "|", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT bucket_id,name,owner,owner_id FROM storage.objects "
         "WHERE bucket_id='driver-documents' AND name='" + object_path.replace("'", "''") + "'; "
         "SELECT policyname,cmd,roles,qual,with_check FROM pg_policies "
         "WHERE schemaname='storage' AND tablename='objects' ORDER BY policyname;"],
        check=True, capture_output=True, text=True, timeout=20
    )
    print("PRIVATE STORAGE OWNER/POLICY DIAGNOSTIC:\\n" + storage_diag.stdout.strip())

    # Evaluate the driver's exact SELECT policy as the authenticated database role.
    # This distinguishes a policy/session predicate failure from an HTTP route issue.
    driver_claims = json.loads(base64.urlsafe_b64decode(users["driver"]["token"].split(".")[1] + "==="))
    claims_sql = json.dumps(driver_claims, separators=(",", ":")).replace("'", "''")
    path_sql = object_path.replace("'", "''")
    rls_diag_sql = (
        "BEGIN; "
        "SELECT set_config('request.jwt.claims','" + claims_sql + "',true); "
        "SET LOCAL ROLE authenticated; "
        "SELECT auth.uid() AS auth_uid, auth.jwt()->>'session_id' AS jwt_session_id, "
        "storage.foldername('" + path_sql + "') AS path_folders, "
        "private.timovo_session_is_active() AS session_active, "
        "EXISTS (SELECT 1 FROM storage.objects o WHERE o.bucket_id='driver-documents' "
        "AND o.name='" + path_sql + "') AS owner_select_visible; ROLLBACK;"
    )
    rls_diag = subprocess.run(
        ["psql", db_url, "-X", "-A", "-F", "|", "-v", "ON_ERROR_STOP=1", "-c", rls_diag_sql],
        check=True, capture_output=True, text=True, timeout=20
    )
    print("PRIVATE STORAGE AUTHENTICATED SELECT DIAGNOSTIC:\\n" + rls_diag.stdout.strip())

    def storage_read(token, expected_success, label):
        headers = {"apikey": anon}
        if token:
            headers["Authorization"] = f"Bearer {token}"
        private_read_url = f"{api}/storage/v1/object/authenticated/driver-documents/{object_path}"
        code, payload, raw_payload = request("GET", private_read_url, headers, expected=None)
        if expected_success and not (200 <= code < 300):
            fail(
                f"{label} could not read its permitted private object "
                f"(HTTP {code}; response={raw_payload[:400]!r})"
            )
        if not expected_success and 200 <= code < 300:
            fail(f"{label} unexpectedly read another user's private object")

    storage_read(users["driver"]["token"], True, "Document owner")
    storage_read(users["other"]["token"], False, "Unrelated authenticated user")
    storage_read(users["admin"]["token"], False, "AAL1 administrator")
    storage_read(aal2_token, True, "AAL2 administrator")
    storage_read(None, False, "Anonymous user")
    print("PASS: private Storage object is readable by its owner and AAL2 admin only")

    # End-to-end motorcycle parcel delivery and proof release, entirely in this
    # disposable local Supabase stack using synthetic Auth users and a fake PNG.
    parcel_create_payload = {
        "p_pickup": "TIMOVO CI parcel pickup",
        "p_destination": "TIMOVO CI parcel destination",
        "p_city": "Igbara-Odo",
        "p_state": "Ekiti",
        "p_pickup_latitude": 7.51,
        "p_pickup_longitude": 5.06,
        "p_destination_latitude": 7.52,
        "p_destination_longitude": 5.07,
        "p_scheduled_at": None,
        "p_category": "documents",
        "p_description": "Synthetic parcel used only by disposable CI",
        "p_weight_kg": 0.5,
        "p_length_cm": 20,
        "p_width_cm": 15,
        "p_height_cm": 2,
        "p_declared_value_ngn": 1000,
        "p_is_fragile": False,
        "p_handling_instructions": "Synthetic CI fixture",
        "p_restricted_items_acknowledged": True,
        "p_recipient_name": "CI Recipient",
        "p_recipient_phone": "+2348012345678",
        "p_policy_version": "TIMOVO-EXPRESS-PARCEL-2026-12-25-v1",
    }
    stale_policy_payload = {**parcel_create_payload, "p_policy_version": "legacy-unversioned"}
    request(
        "POST", f"{api}/rest/v1/rpc/customer_create_motorcycle_parcel_booking",
        {**anon_headers, "Authorization": f"Bearer {users['other']['token']}"},
        stale_policy_payload, expected={400}
    )
    _, parcel_booking_id, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_create_motorcycle_parcel_booking",
        {**anon_headers, "Authorization": f"Bearer {users['other']['token']}"},
        parcel_create_payload, expected={200}
    )
    if not isinstance(parcel_booking_id, str) or not parcel_booking_id:
        fail(f"Passenger parcel booking RPC did not return a booking ID: {parcel_booking_id!r}")
    parcel_policy_snapshot = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT restricted_items_policy_version || '|' || "
         "(restricted_items_acknowledged_at IS NOT NULL)::text "
         "FROM public.booking_parcel_specs "
         f"WHERE booking_id='{parcel_booking_id}'"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip()
    if parcel_policy_snapshot != "TIMOVO-EXPRESS-PARCEL-2026-12-25-v1|true":
        fail(f"Parcel booking did not persist the exact policy acknowledgement: {parcel_policy_snapshot!r}")
    print("PASS: stale parcel policy versions are rejected and the accepted version/time are persisted")

    # Seed only the synthetic assignment; then exercise every delivery state
    # transition through the actual authenticated driver RPC.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "BEGIN; ALTER TABLE public.bookings DISABLE TRIGGER USER; "
         f"UPDATE public.bookings SET driver_id='{driver_id}',status='accepted' WHERE id='{parcel_booking_id}'; "
         "ALTER TABLE public.bookings ENABLE TRIGGER USER; "
         "UPDATE private.parcel_delivery_state SET driver_id='" + driver_id + "',delivery_status='rider_assigned' "
         f"WHERE booking_id='{parcel_booking_id}'; COMMIT;"],
        check=True, capture_output=True, text=True, timeout=20
    )

    _, parcel_status_before, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_get_parcel_delivery_status",
        {**anon_headers, "Authorization": f"Bearer {users['other']['token']}"},
        {"p_booking_id": parcel_booking_id}, expected={200}
    )
    if parcel_status_before.get("status") != "rider_assigned" or not parcel_status_before.get("deliveryPin"):
        fail("Passenger could not read its assigned parcel status and recipient PIN")

    def parcel_driver_update(next_status, pin=None):
        return request(
            "POST", f"{api}/rest/v1/rpc/driver_update_parcel_delivery",
            {**anon_headers, "Authorization": f"Bearer {users['driver']['token']}"},
            {"p_booking_id": parcel_booking_id, "p_next_status": next_status,
             "p_delivery_pin": pin}, expected={200}
        )[1]

    picked_up = parcel_driver_update("picked_up")
    in_transit = parcel_driver_update("in_transit")
    if picked_up.get("status") != "picked_up" or in_transit.get("status") != "in_transit":
        fail("Assigned driver could not advance the parcel through pickup and transit")

    # A correct recipient PIN is not sufficient: the assigned driver must first
    # record the final recipient-handover photo.
    proof_missing = parcel_driver_update("delivered", parcel_status_before["deliveryPin"])
    if proof_missing.get("ok") is not False or proof_missing.get("code") != "PROOF_REQUIRED":
        fail(f"Delivery was not blocked when recipient handover proof was missing: {proof_missing!r}")

    parcel_evidence_path = f"{parcel_booking_id}/{driver_id}/{uuid.uuid4().hex}.png"
    fake_png = b"\x89PNG\r\n\x1a\nTIMOVO disposable parcel proof"
    request(
        "POST", f"{api}/storage/v1/object/parcel-delivery-evidence/{parcel_evidence_path}",
        {**anon_headers, "Authorization": f"Bearer {users['driver']['token']}",
         "Content-Type": "image/png", "x-upsert": "false"},
        fake_png, expected={200}
    )
    # Diagnose each INSERT policy predicate under the exact driver's JWT.
    parcel_claims = json.loads(base64.urlsafe_b64decode(users["driver"]["token"].split(".")[1] + "==="))
    parcel_claims_sql = json.dumps(parcel_claims, separators=(",", ":")).replace("'", "''")
    parcel_path_sql = parcel_evidence_path.replace("'", "''")
    parcel_id_sql = parcel_booking_id.replace("'", "''")
    parcel_driver_sql = driver_id.replace("'", "''")
    parcel_diag_sql = (
        "BEGIN; SELECT set_config('request.jwt.claims','" + parcel_claims_sql + "',true); "
        "SET LOCAL ROLE authenticated; "
        "SELECT auth.uid() AS auth_uid, '" + parcel_driver_sql + "'::uuid AS expected_driver, "
        "private.timovo_session_is_active() AS session_active, "
        "('" + parcel_driver_sql + "'::uuid=auth.uid()) AS driver_matches, "
        "EXISTS(SELECT 1 FROM public.bookings b WHERE b.id='" + parcel_id_sql + "' "
        "AND b.driver_id=auth.uid() AND b.service_type='express' "
        "AND b.status IN ('accepted','arrived','in_progress')) AS booking_matches, "
        "EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=auth.uid()) AS is_admin, "
        "('" + parcel_path_sql + "' LIKE '" + parcel_id_sql + "/' || auth.uid()::text || '/%') AS path_matches; "
        "SELECT policyname, permissive, cmd, roles, with_check FROM pg_policies "
        "WHERE schemaname='public' AND tablename='parcel_delivery_evidence'; ROLLBACK;"
    )
    parcel_diag = subprocess.run(
        ["psql", db_url, "-X", "-A", "-F", "|", "-v", "ON_ERROR_STOP=1", "-c", parcel_diag_sql],
        check=True, capture_output=True, text=True, timeout=20
    )
    print("PARCEL EVIDENCE INSERT DIAGNOSTIC:\\n" + parcel_diag.stdout.strip())

    evidence_status, _, _ = rest(
        "POST", "parcel_delivery_evidence", users["driver"]["token"],
        {"booking_id": parcel_booking_id, "uploaded_by": driver_id,
         "evidence_type": "recipient_handover", "object_path": parcel_evidence_path,
         "mime_type": "image/png", "file_size_bytes": len(fake_png),
         "sha256_hex": hashlib.sha256(fake_png).hexdigest()},
        expected={201}, prefer="return=minimal"
    )
    if evidence_status != 201:
        fail("Assigned driver could not record the uploaded recipient handover proof")

    _, pre_delivery_metadata, _ = rest(
        "GET", "parcel_delivery_evidence", users["other"]["token"],
        query=f"booking_id=eq.{parcel_booking_id}&select=id,object_path", expected={200}
    )
    if pre_delivery_metadata != []:
        fail("Passenger could read parcel proof metadata before delivery was confirmed")

    pre_delivery_object_url = f"{api}/storage/v1/object/authenticated/parcel-delivery-evidence/{parcel_evidence_path}"
    pre_delivery_code, _, _ = request(
        "GET", pre_delivery_object_url,
        {**anon_headers, "Authorization": f"Bearer {users['other']['token']}"},
        expected=None
    )
    if 200 <= pre_delivery_code < 300:
        fail("Passenger could download the proof image before delivery was confirmed")
    pre_delivery_sign_code, _, _ = request(
        "POST", f"{api}/storage/v1/object/sign/parcel-delivery-evidence/{urllib.parse.quote(parcel_evidence_path, safe='/')}",
        {**anon_headers, "Authorization": f"Bearer {users['other']['token']}"},
        {"expiresIn": 300}, expected=None
    )
    if 200 <= pre_delivery_sign_code < 300:
        fail("Passenger could create a signed proof link before delivery was confirmed")

    delivered = parcel_driver_update("delivered", parcel_status_before["deliveryPin"])
    if delivered.get("ok") is not True or delivered.get("status") != "delivered":
        fail(f"Driver could not confirm delivery after proof upload and valid recipient PIN: {delivered!r}")

    _, parcel_status_after, _ = request(
        "POST", f"{api}/rest/v1/rpc/customer_get_parcel_delivery_status",
        {**anon_headers, "Authorization": f"Bearer {users['other']['token']}"},
        {"p_booking_id": parcel_booking_id}, expected={200}
    )
    if (parcel_status_after.get("status") != "delivered"
        or parcel_status_after.get("deliveryPin") is not None
        or not parcel_status_after.get("pickedUpAt")
        or not parcel_status_after.get("inTransitAt")
        or not parcel_status_after.get("deliveredAt")):
        fail(f"Passenger parcel timeline or PIN redaction is incomplete: {parcel_status_after!r}")

    event_order = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT string_agg(event_type, ',' ORDER BY created_at,id) "
         f"FROM private.parcel_delivery_events WHERE booking_id='{parcel_booking_id}'"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip()
    if event_order != "picked_up,in_transit,delivered":
        fail(f"Parcel delivery event timeline is incomplete or out of order: {event_order!r}")

    _, passenger_evidence, _ = rest(
        "GET", "parcel_delivery_evidence", users["other"]["token"],
        query=f"booking_id=eq.{parcel_booking_id}&select=id,evidence_type,object_path", expected={200}
    )
    if not isinstance(passenger_evidence, list) or len(passenger_evidence) != 1:
        fail("Passenger could not read the proof metadata after confirmed delivery")

    signed_code, signed_result, _ = request(
        "POST", f"{api}/storage/v1/object/sign/parcel-delivery-evidence/{urllib.parse.quote(parcel_evidence_path, safe='/')}",
        {**anon_headers, "Authorization": f"Bearer {users['other']['token']}"},
        {"expiresIn": 300}, expected={200}
    )
    signed_path = signed_result.get("signedURL") or signed_result.get("signedUrl")
    if not signed_path:
        fail(f"Passenger could not create a five-minute private proof link: {signed_result!r}")
    signed_url = signed_path if signed_path.startswith("http") else api + (signed_path if signed_path.startswith("/storage/v1/") else "/storage/v1" + signed_path)
    parsed_signed = urllib.parse.urlparse(signed_url)
    signed_token = urllib.parse.parse_qs(parsed_signed.query).get("token", [None])[0]
    if not signed_token:
        fail("Private proof link did not include a signed access token")
    try:
        token_payload = json.loads(base64.urlsafe_b64decode(signed_token.split(".")[1] + "==="))
        seconds_left = int(token_payload["exp"] - time.time())
    except Exception:
        fail("Private proof link token did not contain a readable expiry claim")
    if not 240 <= seconds_left <= 310:
        fail(f"Private proof link expiry is not approximately five minutes: {seconds_left}s")
    _, signed_image, _ = request("GET", signed_url, {"apikey": anon}, expected={200})
    if signed_image != fake_png:
        fail("Unauthenticated temporary proof link did not return the recorded private image")

    _, unrelated_metadata, _ = rest(
        "GET", "parcel_delivery_evidence", users["observer"]["token"],
        query=f"booking_id=eq.{parcel_booking_id}&select=id", expected={200}
    )
    if unrelated_metadata != []:
        fail("Unrelated account could read parcel proof metadata after delivery")
    unrelated_sign_code, _, _ = request(
        "POST", f"{api}/storage/v1/object/sign/parcel-delivery-evidence/{urllib.parse.quote(parcel_evidence_path, safe='/')}",
        {**anon_headers, "Authorization": f"Bearer {users['observer']['token']}"},
        {"expiresIn": 300}, expected=None
    )
    if 200 <= unrelated_sign_code < 300:
        fail("Unrelated account could create a signed proof link after delivery")
    unrelated_read_code, _, _ = request(
        "GET", pre_delivery_object_url,
        {**anon_headers, "Authorization": f"Bearer {users['observer']['token']}"},
        expected=None
    )
    if 200 <= unrelated_read_code < 300:
        fail("Unrelated account could directly download parcel proof after delivery")
    print("PASS: local motorcycle parcel booking, pickup/transit/delivery timeline, proof-required handover, pre-delivery passenger denial, five-minute signed proof link and unrelated-account denial")

    # Remove the synthetic object and users from the local disposable stack.
    request(
        "DELETE", f"{api}/storage/v1/object/driver-documents",
        {**service_headers}, {"prefixes": [object_path]}, expected={200}
    )
    request(
        "DELETE", f"{api}/storage/v1/object/profile-photos",
        {**service_headers}, {"prefixes": [profile_avatar_path]}, expected={200}
    )
    if parcel_evidence_path:
        request(
            "DELETE", f"{api}/storage/v1/object/parcel-delivery-evidence",
            {**service_headers}, {"prefixes": [parcel_evidence_path]}, expected={200}
        )
    if parcel_booking_id:
        subprocess.run(
            ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
             f"DELETE FROM public.parcel_delivery_evidence WHERE booking_id='{parcel_booking_id}'"],
            check=True, capture_output=True, text=True, timeout=20
        )

    # Remove synthetic booking dependants before deleting Auth users.
    # The profiles.customer_id foreign key intentionally protects booking history.
    synthetic_ids = ", ".join(
        f"'{users[role]['id']}'" for role in ("admin", "driver", "other", "observer", "session")
    )
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         f"DELETE FROM public.trip_messages WHERE booking_id IN "
         f"(SELECT id FROM public.bookings WHERE customer_id IN ({synthetic_ids}) "
         f"OR driver_id IN ({synthetic_ids})); "
         f"DELETE FROM public.driver_offers WHERE booking_id IN "
         f"(SELECT id FROM public.bookings WHERE customer_id IN ({synthetic_ids}) "
         f"OR driver_id IN ({synthetic_ids})); "
         f"DELETE FROM public.bookings WHERE customer_id IN ({synthetic_ids}) "
         f"OR driver_id IN ({synthetic_ids});"],
        check=True, capture_output=True, text=True, timeout=20
    )
    # Remove synthetic driver/vehicle compliance rows before deleting Auth
    # users: these intentionally restrictive foreign keys preserve real audit
    # history, so the disposable test must clean its own fixtures explicitly.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         f"DELETE FROM public.vehicle_verification_documents WHERE driver_id IN ({synthetic_ids}); "
         f"DELETE FROM public.driver_verification_documents WHERE driver_id IN ({synthetic_ids}); "
         f"DELETE FROM public.driver_presence WHERE driver_id IN ({synthetic_ids});"],
        check=True, capture_output=True, text=True, timeout=20
    )
    # Compliance reviews intentionally retain administrator foreign keys.
    # Remove only the synthetic Igbara-Odo CI review and its audit before Auth
    # cleanup; never delete or rewrite any live market compliance record.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "DELETE FROM public.service_area_compliance_verification_audit "
         "WHERE service_city_id=(SELECT id FROM public.service_cities "
         "WHERE city='Igbara-Odo' AND state='Ekiti' AND country='Nigeria') "
         "AND service_mode='car_ride' "
         f"AND (review_updated_by IN ({synthetic_ids}) OR verified_by IN ({synthetic_ids})); "
         "DELETE FROM public.service_area_compliance "
         "WHERE service_city_id=(SELECT id FROM public.service_cities "
         "WHERE city='Igbara-Odo' AND state='Ekiti' AND country='Nigeria') "
         "AND service_mode='car_ride' "
         f"AND (updated_by IN ({synthetic_ids}) OR verified_by IN ({synthetic_ids})); "
         f"DELETE FROM public.admin_users WHERE user_id IN ({synthetic_ids});"],
        check=True, capture_output=True, text=True, timeout=20
    )
    # Remove the synthetic dual-control compliance review and its audit row
    # before deleting Auth users referenced by the compliance foreign keys.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         f"DELETE FROM public.service_area_compliance_verification_audit "
         f"WHERE review_updated_by IN ({synthetic_ids}) OR verified_by IN ({synthetic_ids}); "
         f"DELETE FROM public.service_area_compliance "
         f"WHERE updated_by IN ({synthetic_ids}) OR verified_by IN ({synthetic_ids});"],
        check=True, capture_output=True, text=True, timeout=20
    )
    for role in ("admin", "driver", "other", "observer", "session"):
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
