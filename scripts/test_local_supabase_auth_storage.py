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

    # Prove the exact vehicle INSERT policy predicate under the driver's
    # local authenticated JWT context before exercising PostgREST. This makes
    # policy-fixture failures distinguishable from API/schema failures.
    # Reproduce the vehicle INSERT policy using the same local JWT claim shape
    # as PostgREST, then roll back the synthetic row. This separates policy/RLS
    # behavior from any PostgREST request-header or API-layer difference.
    vehicle_policy_probe_sql = f"""
    BEGIN;
    SELECT '--- trigger-disabled INSERT probe ---';
    ALTER TABLE public.vehicles DISABLE TRIGGER guard_vehicle_review_fields_trigger;
    SET LOCAL ROLE authenticated;
    SELECT set_config('request.jwt.claim.sub','{driver_id}',true);
    SELECT set_config('request.jwt.claims','{{"sub":"{driver_id}","role":"authenticated","aal":"aal1"}}',true);
    SELECT auth.uid()::text, current_user, auth.role(),
      (auth.uid()::text = '{driver_id}') AS driver_id_matches,
      EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = auth.uid()) AS own_driver_visible,
      NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = auth.uid()) AS not_admin;
    SELECT
      (('{driver_id}'::uuid = (SELECT auth.uid()))) AS exact_driver_match,
      EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = (SELECT auth.uid())) AS exact_driver_exists,
      NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid())) AS exact_not_admin;
    SELECT json_agg(json_build_object(
      'name', policyname, 'command', cmd, 'roles', roles,
      'permissive', permissive, 'using', qual, 'with_check', with_check
    )) FROM pg_policies WHERE schemaname='public' AND tablename='vehicles';
    INSERT INTO public.vehicles
      (driver_id, vehicle_type, make, model, color, plate_number)
    VALUES
      ('{driver_id}', 'car', 'Toyota', 'Corolla', 'Silver', 'CI-{run_tag[:7].upper()}A');
    RESET ROLE;
    ALTER TABLE public.vehicles ENABLE TRIGGER guard_vehicle_review_fields_trigger;
    SELECT '--- trigger-enabled INSERT probe ---';
    SET LOCAL ROLE authenticated;
    SELECT set_config('request.jwt.claim.sub','{driver_id}',true);
    SELECT set_config('request.jwt.claims','{{"sub":"{driver_id}","role":"authenticated","aal":"aal1"}}',true);
    INSERT INTO public.vehicles
      (driver_id, vehicle_type, make, model, color, plate_number)
    VALUES
      ('{driver_id}', 'car', 'Toyota', 'Corolla', 'Silver', 'CI-{run_tag[:7].upper()}B');
    ROLLBACK;
    """
    vehicle_policy_probe = subprocess.run(
        ["psql", db_url, "-X", "-qAt", "-v", "ON_ERROR_STOP=1", "-c", vehicle_policy_probe_sql],
        check=False, capture_output=True, text=True, timeout=20
    )
    if vehicle_policy_probe.returncode != 0:
        # Isolate whether the vehicle policy's lookup of the caller's own
        # drivers row is being affected by drivers-table RLS. This comparison
        # disables drivers RLS only inside the disposable CI transaction,
        # keeps vehicles RLS enabled, and rolls back the synthetic insert.
        driver_rls_probe_sql = f"""
        BEGIN;
        ALTER TABLE public.vehicles DISABLE TRIGGER guard_vehicle_review_fields_trigger;
        ALTER TABLE public.drivers DISABLE ROW LEVEL SECURITY;
        SET LOCAL ROLE authenticated;
        SELECT set_config('request.jwt.claim.sub','{driver_id}',true);
        SELECT set_config('request.jwt.claims','{{"sub":"{driver_id}","role":"authenticated","aal":"aal1"}}',true);
        INSERT INTO public.vehicles
          (driver_id, vehicle_type, make, model, color, plate_number)
        VALUES
          ('{driver_id}', 'car', 'Toyota', 'Corolla', 'Silver', 'CI-{run_tag[:7].upper()}C');
        ROLLBACK;
        """
        driver_rls_probe = subprocess.run(
            ["psql", db_url, "-X", "-qAt", "-v", "ON_ERROR_STOP=1", "-c", driver_rls_probe_sql],
            check=False, capture_output=True, text=True, timeout=20
        )
        diagnosis = (
            "The vehicle INSERT succeeds only when drivers-table RLS is disabled "
                       if driver_rls_probe.returncode == 0 else
            "The vehicle INSERT still fails when drivers-table RLS is disabled"
        )
        # Narrow down the WITH CHECK expression by rebuilding it incrementally.
        # All DDL and synthetic INSERT attempts run in one disposable transaction
        # and are rolled back. This does not touch hosted TIMOVO.
        policy_clause_probe_sql = f"""
        BEGIN;
        ALTER TABLE public.vehicles DISABLE TRIGGER USER;
        ALTER TABLE public.drivers DISABLE ROW LEVEL SECURITY;
        DROP POLICY IF EXISTS "Registered non-admin drivers add own vehicles" ON public.vehicles;
        CREATE POLICY "Registered non-admin drivers add own vehicles"
          ON public.vehicles FOR INSERT TO authenticated
          WITH CHECK (driver_id = (SELECT auth.uid()));
        SAVEPOINT clause_one;
        SET LOCAL ROLE authenticated;
        SELECT set_config('request.jwt.claim.sub','{driver_id}',true);
        SELECT set_config('request.jwt.claims','{{"sub":"{driver_id}","role":"authenticated","aal":"aal1"}}',true);
        INSERT INTO public.vehicles (driver_id,vehicle_type,make,model,color,plate_number)
          VALUES ('{driver_id}','car','Toyota','Corolla','Silver','CI-{run_tag[:7].upper()}D');
        ROLLBACK TO SAVEPOINT clause_one;
        RESET ROLE;
        DROP POLICY "Registered non-admin drivers add own vehicles" ON public.vehicles;
        CREATE POLICY "Registered non-admin drivers add own vehicles"
          ON public.vehicles FOR INSERT TO authenticated
          WITH CHECK (
            driver_id = (SELECT auth.uid())
            AND EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = (SELECT auth.uid()))
          );
        SAVEPOINT clause_two;
        SET LOCAL ROLE authenticated;
        SELECT set_config('request.jwt.claim.sub','{driver_id}',true);
        SELECT set_config('request.jwt.claims','{{"sub":"{driver_id}","role":"authenticated","aal":"aal1"}}',true);
        INSERT INTO public.vehicles (driver_id,vehicle_type,make,model,color,plate_number)
          VALUES ('{driver_id}','car','Toyota','Corolla','Silver','CI-{run_tag[:7].upper()}E');
        ROLLBACK TO SAVEPOINT clause_two;
        RESET ROLE;
        DROP POLICY "Registered non-admin drivers add own vehicles" ON public.vehicles;
        CREATE POLICY "Registered non-admin drivers add own vehicles"
          ON public.vehicles FOR INSERT TO authenticated
          WITH CHECK (
            driver_id = (SELECT auth.uid())
            AND EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = (SELECT auth.uid()))
            AND NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid()))
          );
        SAVEPOINT clause_three;
        SET LOCAL ROLE authenticated;
        SELECT set_config('request.jwt.claim.sub','{driver_id}',true);
        SELECT set_config('request.jwt.claims','{{"sub":"{driver_id}","role":"authenticated","aal":"aal1"}}',true);
        INSERT INTO public.vehicles (driver_id,vehicle_type,make,model,color,plate_number)
          VALUES ('{driver_id}','car','Toyota','Corolla','Silver','CI-{run_tag[:7].upper()}F');
        ROLLBACK TO SAVEPOINT clause_three;
        RESET ROLE;
        ROLLBACK;
        """
        clause_probe = subprocess.run(
            ["psql", db_url, "-X", "-qAt", "-v", "ON_ERROR_STOP=0", "-c", policy_clause_probe_sql],
            check=False, capture_output=True, text=True, timeout=20
        )
        fail(
            f"Vehicle INSERT failed under the normal authenticated PostgreSQL session. {diagnosis}; "
            f"normal_stdout={vehicle_policy_probe.stdout.strip()!r}; "
            f"normal_stderr={vehicle_policy_probe.stderr.strip()!r}; "
            f"drivers_rls_stdout={driver_rls_probe.stdout.strip()!r}; "
            f"drivers_rls_stderr={driver_rls_probe.stderr.strip()!r}; "
            f"incremental_policy_stdout={clause_probe.stdout.strip()!r}; "
            f"incremental_policy_stderr={clause_probe.stderr.strip()!r}"
        )

    vehicle_payload = {
        "driver_id": driver_id, "vehicle_type": "car", "make": "Toyota",
        "model": "Corolla", "color": "Silver",
        "plate_number": f"CI-{run_tag[:8].upper()}"
    }
    vehicle_payload["plate_number"] = f"CI-{run_tag[:8].upper()}R"
    rest(
        "POST", "vehicles", users["driver"]["token"], vehicle_payload,
        expected={201}, prefer="return=minimal"
    )
    _, own_vehicle, _ = rest(
        "GET", "vehicles", users["driver"]["token"],
        query=f"driver_id=eq.{driver_id}&plate_number=eq.{vehicle_payload['plate_number']}&select=id,verification_status",
        expected={200}
    )
    if not isinstance(own_vehicle, list) or len(own_vehicle) != 1:
        fail("Vehicle INSERT succeeded without RETURNING, but the owner could not read the new vehicle")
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
    booking_diagnostics = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT jsonb_build_object("
         "'policies',(SELECT jsonb_agg(jsonb_build_object('name',policyname,'cmd',cmd,'permissive',permissive,'roles',roles,'qual',qual,'with_check',with_check)) FROM pg_policies WHERE schemaname='public' AND tablename='bookings'),"
         "'table_rls',(SELECT jsonb_build_object('enabled',c.relrowsecurity,'forced',c.relforcerowsecurity) FROM pg_class c WHERE c.oid='public.bookings'::regclass),"
         "'triggers',(SELECT jsonb_agg(jsonb_build_object('name',t.tgname,'definition',pg_get_triggerdef(t.oid),'function',pg_get_functiondef(t.tgfoid))) FROM pg_trigger t WHERE t.tgrelid='public.bookings'::regclass AND NOT t.tgisinternal),"
         "'profile_role',(SELECT role FROM public.profiles WHERE id='" + passenger_id + "'::uuid),"
         "'is_admin',(SELECT EXISTS(SELECT 1 FROM public.admin_users WHERE user_id='" + passenger_id + "'::uuid)),"
         "'has_driver_row',(SELECT EXISTS(SELECT 1 FROM public.drivers WHERE id='" + passenger_id + "'::uuid)),"
         "'service_city_active',(SELECT EXISTS(SELECT 1 FROM public.service_cities WHERE lower(city)='igbara-odo' AND lower(state)='ekiti' AND country='Nigeria' AND is_active=true)),"
         "'insert_grant',has_table_privilege('authenticated','public.bookings','INSERT'))::text"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip()
    print("BOOKING INSERT DIAGNOSTICS: " + booking_diagnostics)
    # Reproduce the passenger INSERT as the authenticated PostgreSQL role with
    # the same JWT claims. This isolates policy/trigger behavior from PostgREST.
    booking_id = str(uuid.uuid4())
    booking_policy_probe_sql = f"""
    BEGIN;
    SET LOCAL ROLE authenticated;
    SELECT set_config('request.jwt.claim.sub','{passenger_id}',true);
    SELECT set_config('request.jwt.claims','{{"sub":"{passenger_id}","role":"authenticated","aal":"aal1"}}',true);
    SELECT jsonb_build_object(
      'auth_uid',auth.uid(),
      'customer_matches',('{passenger_id}'::uuid = auth.uid()),
      'pending_status_ok',('pending'::text = 'pending'::text),
      'driver_null_ok',(NULL::uuid IS NULL),
      'admin_exclusion_ok',NOT EXISTS(
        SELECT 1 FROM public.admin_users a WHERE a.user_id=auth.uid()
      )
    );
    INSERT INTO public.bookings
      (id,customer_id,service_type,pickup,destination,city,state,vehicle_type,customer_offer,status)
    VALUES
      ('{booking_id}','{passenger_id}','ride','TIMOVO CI pickup','TIMOVO CI destination',
       'Igbara-Odo','Ekiti','car',1500,'pending');
    ROLLBACK;
    """
    booking_policy_probe = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=0", "-c", booking_policy_probe_sql],
        check=False, capture_output=True, text=True, timeout=20
    )
    print("BOOKING AUTHENTICATED SQL PROBE: " +
          json.dumps({"returncode": booking_policy_probe.returncode,
                      "stdout": booking_policy_probe.stdout.strip(),
                      "stderr": booking_policy_probe.stderr.strip()}))
    booking_id = str(uuid.uuid4())
    booking_payload["id"] = booking_id
    rest(
        "POST", "bookings", users["other"]["token"], booking_payload,
        expected={201}, prefer="return=minimal"
    )
    print("PASS: passenger INSERT accepted without coupling it to SELECT/RETURNING visibility")
    _, passenger_booking, _ = rest(
        "GET", "bookings", users["other"]["token"],
        query=f"id=eq.{booking_id}&select=id,customer_id,status,driver_id", expected={200}
    )
    if not isinstance(passenger_booking, list) or len(passenger_booking) != 1:
        fail("Passenger could not read its own newly created booking")
    if passenger_booking[0].get("customer_id") != passenger_id or passenger_booking[0].get("status") != "pending" or passenger_booking[0].get("driver_id") is not None:
        fail("New passenger booking did not remain owned, pending, and unassigned")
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
    # Verify the RPC's committed database state immediately, before any other
    # request can obscure which transition failed.
    _, counter_state, _ = rest(
        "GET", "driver_offers", users["other"]["token"],
        query=f"id=eq.{offer_id}&select=id,status,negotiation_status,offered_fare,passenger_counter_fare",
        expected={200}
    )
    if not isinstance(counter_state, list) or len(counter_state) != 1:
        fail("Passenger counteroffer RPC returned success but its offer could not be read back")
    if counter_state[0].get("negotiation_status") != "countered" or float(counter_state[0].get("passenger_counter_fare") or 0) != 1100:
        fail("Passenger counteroffer RPC returned success but did not persist the expected countered state: " + json.dumps(counter_state[0]))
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
    diagnostic_sql = (
        "SELECT jsonb_build_object("
        "'booking', (SELECT jsonb_build_object('id',id,'customer_id',customer_id,'status',status,'driver_id',driver_id) FROM public.bookings WHERE id=(SELECT booking_id FROM public.driver_offers WHERE id='" + offer_id + "'::uuid)), "
        "'offer', (SELECT jsonb_build_object('id',id,'booking_id',booking_id,'driver_id',driver_id,'status',status,'negotiation_status',negotiation_status,'passenger_counter_fare',passenger_counter_fare) FROM public.driver_offers WHERE id='" + offer_id + "'::uuid), "
        "'driver', (SELECT jsonb_build_object('id',id,'is_available',is_available,'verification_status',verification_status) FROM public.drivers WHERE id='" + driver_id + "'::uuid), "
        "'function', pg_get_functiondef('public.driver_respond_to_counteroffer(uuid,boolean)'::regprocedure)"
        ")::text"
    )
    diagnostic = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c", diagnostic_sql],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip()
    print("COUNTEROFFER DECLINE PRECHECK:", diagnostic)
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
        # Show the database/API diagnostic while redacting credentials and tokens.
        detail = (exc.stderr or exc.stdout or "").strip()
        detail = re.sub(r"(?i)(service_role|anon|access_token|refresh_token|password|secret)(\\s*[=:]\\s*)[^\\s,;]+", r"\\1\\2[REDACTED]", detail)
        detail = re.sub(r"eyJ[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+", "[JWT REDACTED]", detail)
        fail(f"local integration command failed with exit code {exc.returncode}: {detail[-1200:]}")
