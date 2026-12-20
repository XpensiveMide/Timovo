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

    # The hosted auth.users trigger itself is outside the public-schema dump,
    # but its handler is part of the captured application schema. Verify the
    # actual handler before installing the equivalent trigger in this disposable DB.
    db_url = os.environ.get("LOCAL_DB_URL")
    if not db_url:
        fail("LOCAL_DB_URL is missing")
    handler = subprocess.run(
        ["psql", db_url, "-X", "-A", "-t", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT pg_get_functiondef('public.handle_new_user()'::regprocedure)"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.lower()
    normalized_handler = re.sub(r"\s+", " ", handler)
    if "insert into public.profiles" not in normalized_handler or "new.id" not in normalized_handler:
        fail("Auth signup handler does not create a profile for the newly registered Auth user")
    if "raw_user_meta_data" not in normalized_handler or "full_name" not in normalized_handler:
        fail("Auth signup handler does not map the signup full_name metadata into the profile")

    # Recreate the hosted trigger binding in the disposable local stack so
    # Auth-created synthetic users exercise the verified handler end-to-end.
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
            {**service_headers}, {"email": email, "password": password, "email_confirm": True,
             "user_metadata": {"full_name": f"TIMOVO Test {role} {run_tag}"}},
            expected={200, 201}
        )
        user_id = (created.get("user") or created).get("id")
        if not user_id:
            fail(f"Auth did not return the synthetic {role} user ID")
        _, signup_profile, _ = request(
            "GET", f"{api}/rest/v1/profiles?id=eq.{user_id}&select=id,full_name",
            service_headers, expected={200}
        )
        expected_name = f"TIMOVO Test {role} {run_tag}"
        if (not isinstance(signup_profile, list) or len(signup_profile) != 1
                or signup_profile[0].get("id") != user_id
                or signup_profile[0].get("full_name") != expected_name):
            fail(f"Auth signup did not create the expected profile/name for {role}")
        _, session, _ = request(
            "POST", f"{api}/auth/v1/token?grant_type=password",
            anon_headers, {"email": email, "password": password}, expected={200}
        )
        if not session.get("access_token"):
            fail(f"Password sign-in did not return a token for {role}")
        # Confirm the access token resolves to the exact Auth user returned by
        # the admin-create endpoint before using it in RLS/trigger integration
        # tests. This catches fixture/session mix-ups before they look like
        # production ownership-policy failures.
        _, authenticated_user, _ = request(
            "GET", f"{api}/auth/v1/user",
            {"apikey": anon, "Authorization": f"Bearer {session['access_token']}"},
            expected={200}
        )
        token_user_id = authenticated_user.get("id")
        if token_user_id != user_id:
            fail(
                f"Auth fixture identity mismatch for {role}: "
                f"created_user_id={user_id}, token_user_id={token_user_id}"
            )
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
    _, profile_after_refresh, _ = rest(
        "GET", "profiles", users["driver"]["token"],
        query=f"id=eq.{driver_id}&select=id,full_name", expected={200}
    )
    if (not isinstance(profile_after_refresh, list) or len(profile_after_refresh) != 1
            or profile_after_refresh[0].get("full_name") != "TIMOVO Synthetic Driver"):
        fail("Profile name did not survive a fresh profile read")
    _, cross_profile_update, _ = rest(
        "PATCH", "profiles", users["other"]["token"],
        {"full_name": "Unauthorized Change"},
        query=f"id=eq.{driver_id}&select=id",
        expected={200}, prefer="return=representation"
    )
    if cross_profile_update != []:
        fail("Unrelated user modified another user's profile")
    print("PASS: profile RLS permits owner read/update and blocks cross-user access")

    # Reproduce the profile-photo upload and refresh path in the disposable stack.
    # The public bucket is needed for getPublicUrl(); uploads remain owner-folder only.
    profile_bucket = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT CASE WHEN public AND file_size_limit=5242880 "
         "AND allowed_mime_types @> ARRAY['image/png']::text[] THEN 'ready' ELSE 'invalid' END "
         "FROM storage.buckets WHERE id='profile-photos'"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip()
    if profile_bucket != "ready":
        fail("profile-photos bucket is missing or its public/read upload limits do not match the app")
    avatar_path = f"{driver_id}/{run_tag}-avatar.png"
    avatar_bytes = base64.b64decode(
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jWQAAAABJRU5ErkJggg=="
    )
    avatar_upload_url = f"{api}/storage/v1/object/profile-photos/{avatar_path}"
    request(
        "POST", avatar_upload_url,
        {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}",
         "Content-Type": "image/png", "x-upsert": "false"},
        avatar_bytes, expected={200}
    )
    _, forged_avatar_upload, _ = request(
        "POST", f"{api}/storage/v1/object/profile-photos/{driver_id}/{run_tag}-forged.png",
        {"apikey": anon, "Authorization": f"Bearer {users['other']['token']}",
         "Content-Type": "image/png", "x-upsert": "false"},
        avatar_bytes, expected={400, 401, 403}
    )
    avatar_public_url = f"{api}/storage/v1/object/public/profile-photos/{avatar_path}"
    avatar_read_status, _, _ = request("GET", avatar_public_url, {"apikey": anon}, expected=None)
    if not 200 <= avatar_read_status < 300:
        fail(f"Public profile photo URL could not be read after upload (HTTP {avatar_read_status})")
    _, avatar_saved, _ = rest(
        "PATCH", "profiles", users["driver"]["token"],
        {"avatar_url": avatar_public_url},
        query=f"id=eq.{driver_id}&select=id,avatar_url",
        expected={200}, prefer="return=representation"
    )
    if not isinstance(avatar_saved, list) or len(avatar_saved) != 1 or avatar_saved[0].get("avatar_url") != avatar_public_url:
        fail("Profile photo URL was not persisted to profiles.avatar_url")
    # Match the actual profile editor's combined save payload: name, phone,
    # and avatar must survive together, not merely in separate isolated updates.
    profile_phone = f"080{uuid.uuid4().int % 100000000:08d}"
    _, combined_profile_save, _ = rest(
        "PATCH", "profiles", users["driver"]["token"],
        {"full_name": "TIMOVO Profile Persistence Check",
         "phone": profile_phone, "avatar_url": avatar_public_url},
        query=f"id=eq.{driver_id}&select=id,full_name,phone,avatar_url",
        expected={200}, prefer="return=representation"
    )
    if (not isinstance(combined_profile_save, list) or len(combined_profile_save) != 1
            or combined_profile_save[0].get("full_name") != "TIMOVO Profile Persistence Check"
            or combined_profile_save[0].get("phone") != profile_phone
            or combined_profile_save[0].get("avatar_url") != avatar_public_url):
        fail("Combined profile save did not confirm name, phone, and avatar together")
    _, avatar_after_refresh, _ = rest(
        "GET", "profiles", users["driver"]["token"],
        query=f"id=eq.{driver_id}&select=id,full_name,phone,avatar_url", expected={200}
    )
    if (not isinstance(avatar_after_refresh, list) or len(avatar_after_refresh) != 1
            or avatar_after_refresh[0].get("full_name") != "TIMOVO Profile Persistence Check"
            or avatar_after_refresh[0].get("phone") != profile_phone
            or avatar_after_refresh[0].get("avatar_url") != avatar_public_url):
        fail("Combined profile name, phone, and photo did not survive a fresh profile read")
    request(
        "DELETE", f"{api}/storage/v1/object/profile-photos",
        service_headers, {"prefixes": [avatar_path]}, expected={200}
    )
    print("PASS: profile photo upload is owner-folder restricted; combined name, phone, and avatar save survives a fresh profile read")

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
    # Check the exact JWT context PostgREST supplies to SQL triggers. The
    # direct psql probe above sets claims manually, so it cannot by itself prove
    # the HTTP session reaches auth.uid() with the expected passenger identity.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "CREATE OR REPLACE FUNCTION public.ci_auth_context_probe() "
         "RETURNS jsonb LANGUAGE sql STABLE AS $$ "
         "SELECT jsonb_build_object('uid', auth.uid(), 'role', auth.role(), "
         "'claims', current_setting('request.jwt.claims', true)) $$; "
         "NOTIFY pgrst, 'reload schema'"],
        check=True, capture_output=True, text=True, timeout=20
    )
    # PostgREST reloads its schema cache asynchronously after NOTIFY. Poll
    # briefly for the new test-only RPC instead of treating the normal cache
    # propagation window as an integration failure.
    auth_probe_headers = {
        "apikey": anon,
        "Authorization": f"Bearer {users['other']['token']}",
    }
    auth_probe_url = f"{api}/rest/v1/rpc/ci_auth_context_probe"
    auth_probe_deadline = time.monotonic() + 15
    while True:
        auth_probe_status, http_auth_context, auth_probe_payload = request(
            "POST", auth_probe_url, auth_probe_headers, {}, expected=None
        )
        if auth_probe_status == 200:
            break
        if auth_probe_status != 404 or time.monotonic() >= auth_probe_deadline:
            fail(
                "PostgREST auth-context probe did not become available after "
                f"schema reload: HTTP {auth_probe_status}; "
                f"body={auth_probe_payload[:400]!r}"
            )
        time.sleep(0.5)
    http_auth_uid = (http_auth_context or {}).get("uid")
    http_auth_role = (http_auth_context or {}).get("role")
    if http_auth_uid != passenger_id or http_auth_role != "authenticated":
        fail(
            "PostgREST booking session has an unexpected SQL JWT identity: "
            f"uid={http_auth_uid!r}, role={http_auth_role!r}, "
            f"expected_uid={passenger_id!r}, expected_role='authenticated'"
        )
    print("PASS: PostgREST supplies the passenger's expected auth.uid() and authenticated role")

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

    # Current TIMOVO pricing is strict driver-set pricing, not fare negotiation.
    # Verify legacy counteroffer fields are forcibly inert even if a caller tries
    # to insert them, and that authenticated clients cannot execute legacy RPCs.
    # Bypass only the unrelated driver eligibility/vehicle validation triggers
    # for this synthetic row. Keep timovo_driver_set_fares_only enabled so this
    # test directly proves that legacy negotiation fields are forced inert.
    legacy_offer_sql = f"""
    BEGIN;
    ALTER TABLE public.driver_offers DISABLE TRIGGER validate_driver_offer_trigger;
    ALTER TABLE public.driver_offers DISABLE TRIGGER validate_driver_offer_vehicle_trigger;
    INSERT INTO public.driver_offers
      (booking_id,driver_id,offered_fare,vehicle_id,negotiation_enabled,
       negotiation_status,passenger_counter_fare)
    VALUES ('{booking_id}','{driver_id}',1500,NULL,true,'countered',1100)
    RETURNING jsonb_build_object('negotiation_enabled',negotiation_enabled,
      'negotiation_status',negotiation_status,
      'passenger_counter_fare',passenger_counter_fare)::text;
    ALTER TABLE public.driver_offers ENABLE TRIGGER validate_driver_offer_trigger;
    ALTER TABLE public.driver_offers ENABLE TRIGGER validate_driver_offer_vehicle_trigger;
    COMMIT;
    """
    legacy_offer = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c", legacy_offer_sql],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip().splitlines()
    legacy_state = next((line for line in reversed(legacy_offer) if line.startswith("{")), None)
    if not legacy_state:
        fail("Could not read back the synthetic legacy-offer trigger result")
    legacy_state = json.loads(legacy_state)
    if legacy_state.get("negotiation_enabled") is not False or legacy_state.get("negotiation_status") != "none" or legacy_state.get("passenger_counter_fare") is not None:
        fail("Legacy counteroffer fields were not forced inert by the driver-set-fares trigger: " + json.dumps(legacy_state))
    legacy_acl = subprocess.run(
        ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
         "SELECT jsonb_build_object("
         "'customer_counter',has_function_privilege('authenticated','public.customer_counter_driver_offer(uuid,numeric)','EXECUTE'),"
         "'driver_counter',has_function_privilege('authenticated','public.driver_counter_customer_offer(uuid,numeric)','EXECUTE'),"
         "'driver_respond',has_function_privilege('authenticated','public.driver_respond_to_counteroffer(uuid,boolean)','EXECUTE'),"
         "'customer_decline_revision',has_function_privilege('authenticated','public.customer_decline_driver_counteroffer(uuid)','EXECUTE'))::text"],
        check=True, capture_output=True, text=True, timeout=20
    ).stdout.strip()
    legacy_permissions = json.loads(legacy_acl)
    if legacy_permissions.get("customer_counter") is not True:
        fail("Authenticated passengers must retain the compatibility RPC so old clients receive an explicit unsupported response: " + json.dumps(legacy_permissions))
    if any(legacy_permissions.get(name) for name in ("driver_counter", "driver_respond", "customer_decline_revision")):
        fail("Obsolete driver-side negotiation RPCs remain executable by authenticated users: " + json.dumps(legacy_permissions))
    if subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "DO $counteroffer_check$ DECLARE v_message text; BEGIN "
         "IF has_function_privilege('anon','public.customer_counter_driver_offer(uuid,numeric)','EXECUTE') THEN "
         "RAISE EXCEPTION 'Anonymous users must not execute the compatibility RPC'; END IF; "
         "BEGIN PERFORM public.customer_counter_driver_offer(NULL::uuid,NULL::numeric); "
         "RAISE EXCEPTION 'Legacy passenger counteroffer unexpectedly returned success'; "
         "EXCEPTION WHEN SQLSTATE '0A000' THEN GET STACKED DIAGNOSTICS v_message = MESSAGE_TEXT; "
         "IF v_message <> 'Passenger counteroffers are not supported. Accept or decline the driver''s quoted fare.' THEN "
         "RAISE EXCEPTION 'Unexpected legacy counteroffer rejection message: %', v_message; END IF; "
         "END; END $counteroffer_check$;"],
        check=False, capture_output=True, text=True, timeout=20
    ).returncode != 0:
        fail("Legacy passenger counteroffer compatibility RPC did not return the explicit unsupported response")
    print("PASS: strict driver-set pricing forces legacy counteroffer fields inert, rejects passenger counters explicitly, and revokes obsolete driver-side negotiation RPCs")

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
    # TIMOVO intentionally enforces a three-second minimum interval between
    # accepted location writes per active trip. The ownership-denial probe above
    # must not weaken that production guard; wait out the real interval before
    # verifying that the legitimate driver can update its own location.
    time.sleep(3.1)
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
        "POST", f"{api}/rest/v1/rpc/assert_admin_mfa",
        rpc_headers, {}, expected={401, 403}
    )
    print("PASS: real AAL1 admin session was denied by assert_admin_mfa")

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
        "POST", f"{api}/rest/v1/rpc/assert_admin_mfa",
        {**anon_headers, "Authorization": f"Bearer {aal2_token}"},
        {}, expected={200, 204}
    )
    print("PASS: GoTrue TOTP enrollment/challenge/verification issued AAL2 and assert_admin_mfa accepted it")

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

    # Run a real two-session race against the restored integrated Supabase schema.
    # Both synthetic drivers receive current document metadata and matching private
    # Storage objects; the production eligibility helpers are not stubbed or replaced.
    observer_id = str(uuid.UUID(users["observer"]["id"]))
    race_vehicle_b_id = str(uuid.uuid4())
    race_booking_id = str(uuid.uuid4())
    race_offer_a = str(uuid.uuid4())
    race_offer_b = str(uuid.uuid4())
    race_driver_ids = [driver_id, observer_id]
    race_vehicle_ids = [vehicle_id, race_vehicle_b_id]
    race_object_paths = {"driver-documents": [], "vehicle-documents": []}

    def upload_race_document(bucket, path):
        request(
            "POST", f"{api}/storage/v1/object/{bucket}/{path}",
            {**service_headers, "Content-Type": "application/pdf", "x-upsert": "false"},
            fake_pdf, expected={200}
        )
        race_object_paths[bucket].append(path)

    race_doc_rows = []
    for index, (race_driver_id, race_vehicle_id) in enumerate(zip(race_driver_ids, race_vehicle_ids)):
        identity_path = f"{race_driver_id}/{run_tag}-race-identity-{index}.pdf"
        licence_path = f"{race_driver_id}/{run_tag}-race-licence-{index}.pdf"
        registration_path = f"{race_driver_id}/{race_vehicle_id}/{run_tag}-race-registration-{index}.pdf"
        insurance_path = f"{race_driver_id}/{race_vehicle_id}/{run_tag}-race-insurance-{index}.pdf"
        for bucket, object_path_value in (
            ("driver-documents", identity_path),
            ("driver-documents", licence_path),
            ("vehicle-documents", registration_path),
            ("vehicle-documents", insurance_path),
        ):
            upload_race_document(bucket, object_path_value)
        race_doc_rows.extend([
            f"""SELECT set_config('request.jwt.claim.sub','{race_driver_id}',true);
                SELECT set_config('request.jwt.claims','{{"sub":"{race_driver_id}","role":"authenticated","aal":"aal1"}}',true);
                INSERT INTO public.driver_verification_documents
                (driver_id,document_type,object_path,review_status,valid_until)
                VALUES ('{race_driver_id}','identity','{identity_path}','approved',NULL),
                       ('{race_driver_id}','drivers_license','{licence_path}','approved',CURRENT_DATE+365);""",
            f"""SELECT set_config('request.jwt.claim.sub','{race_driver_id}',true);
                SELECT set_config('request.jwt.claims','{{"sub":"{race_driver_id}","role":"authenticated","aal":"aal1"}}',true);
                INSERT INTO public.vehicle_verification_documents
                (vehicle_id,driver_id,document_type,object_path,review_status,valid_until)
                VALUES ('{race_vehicle_id}','{race_driver_id}','vehicle_registration','{registration_path}','approved',CURRENT_DATE+365),
                       ('{race_vehicle_id}','{race_driver_id}','insurance','{insurance_path}','approved',CURRENT_DATE+365);""",
        ])

    race_seed_sql = f"""
    INSERT INTO public.drivers
      (id,verification_status,is_available,vehicle_arrangement,operating_state,operating_city)
    VALUES ('{observer_id}','approved',false,'own_vehicle','Ekiti','Igbara-Odo')
    ON CONFLICT (id) DO UPDATE SET verification_status='approved',is_available=false,
      operating_state='Ekiti',operating_city='Igbara-Odo';
    UPDATE public.drivers SET verification_status='approved',is_available=false,
      vehicle_arrangement='own_vehicle',
      operating_state='Ekiti',operating_city='Igbara-Odo'
    WHERE id='{driver_id}';
    INSERT INTO public.vehicles
      (id,driver_id,vehicle_type,make,model,color,plate_number,verification_status)
    VALUES ('{race_vehicle_b_id}','{observer_id}','car','Honda','Accord','Black',
      'CI-{run_tag[:8].upper()}B','pending');
    INSERT INTO public.service_cities(city,state,country,is_active)
      VALUES ('Igbara-Odo','Ekiti','Nigeria',true)
      ON CONFLICT (city,state,country) DO UPDATE SET is_active=true;
    {''.join(race_doc_rows)}
    -- These synthetic approved vehicles represent an admin-reviewed state.
    -- Bypass only the admin-only review-field guard while seeding local CI fixtures;
    -- keep the real document integrity triggers and eligibility functions active.
    ALTER TABLE public.vehicles DISABLE TRIGGER guard_vehicle_review_fields_trigger;
    UPDATE public.vehicles SET verification_status='approved',
      color='Silver',make='Toyota',model='Corolla'
    WHERE id='{vehicle_id}';
    UPDATE public.vehicles SET verification_status='approved'
    WHERE id='{race_vehicle_b_id}';
    ALTER TABLE public.vehicles ENABLE TRIGGER guard_vehicle_review_fields_trigger;

    INSERT INTO public.driver_presence(driver_id,latitude,longitude,updated_at)
      VALUES ('{driver_id}',7.5,5.0,now()),('{observer_id}',7.5,5.0,now())
      ON CONFLICT (driver_id) DO UPDATE SET latitude=excluded.latitude,
        longitude=excluded.longitude,updated_at=excluded.updated_at;
    UPDATE public.drivers SET is_available=true
    WHERE id IN ('{driver_id}','{observer_id}');
    -- The SQL fixture runs as the database owner, so set the passenger JWT
    -- context explicitly before exercising the real booking INSERT trigger.
    SELECT set_config('request.jwt.claim.sub','{passenger_id}',true);
    SELECT set_config('request.jwt.claims','{{"sub":"{passenger_id}","role":"authenticated","aal":"aal1"}}',true);
    INSERT INTO public.bookings
      (id,customer_id,service_type,pickup,destination,city,state,vehicle_type,
       status,scheduled_at,journey_type)
    VALUES ('{race_booking_id}','{passenger_id}','ride','CI race pickup',
      'CI race destination','Igbara-Odo','Ekiti','car','pending',
      NULL,'local');
    -- Offers are seeded after the real document-review RPCs approve both drivers.
    CREATE OR REPLACE FUNCTION public.fixture_delay_integrated_acceptance()
    RETURNS trigger LANGUAGE plpgsql AS $function$
    BEGIN
      IF NEW.id='{race_booking_id}' AND NEW.status='accepted' AND OLD.status='pending' THEN
        PERFORM pg_sleep(1.5);
      END IF;
      RETURN NEW;
    END;
    $function$;
    DROP TRIGGER IF EXISTS fixture_delay_integrated_acceptance ON public.bookings;
    CREATE TRIGGER fixture_delay_integrated_acceptance
      BEFORE UPDATE ON public.bookings
      FOR EACH ROW EXECUTE FUNCTION public.fixture_delay_integrated_acceptance();
    """
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", race_seed_sql],
        check=True, capture_output=True, text=True, timeout=30
    )

    # The real INSERT guard intentionally forces every driver upload to pending.
    # Approve these disposable fixtures through the same MFA-protected RPCs used
    # by administrators; do not disable document review or integrity triggers.
    admin_review_headers = {
        **anon_headers,
        "Authorization": f"Bearer {aal2_token}",
    }

    def approve_fixture_document(table, rpc, object_path_value):
        lookup = subprocess.run(
            ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
             f"SELECT id FROM public.{table} WHERE object_path='{object_path_value}'"],
            check=True, capture_output=True, text=True, timeout=20
        ).stdout.strip()
        if not lookup:
            fail(f"Could not find seeded {table} fixture for {object_path_value}")
        review_status, review_result, review_body = request(
            "POST", f"{api}/rest/v1/rpc/{rpc}", admin_review_headers,
            {"p_document_id": lookup, "p_status": "approved",
             "p_admin_note": "Disposable local CI fixture"},
            expected={200}
        )
        if not isinstance(review_result, dict) or review_result.get("review_status") != "approved":
            fail(
                f"{rpc} did not confirm approval for {table} fixture {lookup}; "
                f"HTTP {review_status}, response={review_body[:500]!r}"
            )
        persisted = subprocess.run(
            ["psql", db_url, "-X", "-At", "-v", "ON_ERROR_STOP=1", "-c",
             f"SELECT review_status FROM public.{table} WHERE id='{lookup}'"],
            check=True, capture_output=True, text=True, timeout=20
        ).stdout.strip()
        if persisted != "approved":
            fail(
                f"{rpc} returned approval but {table} fixture {lookup} persisted as "
                f"{persisted!r}; response={review_body[:500]!r}"
            )

    for index, (race_driver_id, race_vehicle_id) in enumerate(zip(race_driver_ids, race_vehicle_ids)):
        approve_fixture_document(
            "driver_verification_documents", "admin_review_driver_document",
            f"{race_driver_id}/{run_tag}-race-identity-{index}.pdf"
        )
        approve_fixture_document(
            "driver_verification_documents", "admin_review_driver_document",
            f"{race_driver_id}/{run_tag}-race-licence-{index}.pdf"
        )
        approve_fixture_document(
            "vehicle_verification_documents", "admin_review_vehicle_document",
            f"{race_driver_id}/{race_vehicle_id}/{run_tag}-race-registration-{index}.pdf"
        )
        approve_fixture_document(
            "vehicle_verification_documents", "admin_review_vehicle_document",
            f"{race_driver_id}/{race_vehicle_id}/{run_tag}-race-insurance-{index}.pdf"
        )
    eligibility_sql = f"""
    DO $eligibility_check$
    BEGIN
      IF NOT public.driver_has_current_license('{driver_id}')
         OR NOT public.driver_has_current_license('{observer_id}') THEN
        RAISE EXCEPTION 'Integrated race drivers must pass approved identity/licence and private Storage eligibility checks';
      END IF;
      IF NOT public.vehicle_has_current_documents('{vehicle_id}')
         OR NOT public.vehicle_has_current_documents('{race_vehicle_b_id}') THEN
        RAISE EXCEPTION 'Integrated race vehicles must pass approved document and private Storage eligibility checks';
      END IF;
    END;
    $eligibility_check$;
    """
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", eligibility_sql],
        check=True, capture_output=True, text=True, timeout=20
    )
    print("PASS: real driver and vehicle eligibility checks passed after MFA-protected document approval")
    print("PASS: synthetic race documents were approved through the real AAL2 administrator review RPCs")

    # The primary driver application starts with no_vehicle. The synthetic
    # race vehicle represents a reviewed own-vehicle setup, so align that
    # fixture state and go online only after the real document approvals.
    race_online_sql = f"""
    SELECT set_config('request.jwt.claim.sub','{driver_id}',false);
    SELECT set_config('request.jwt.claims','{{"sub":"{driver_id}","role":"authenticated","aal":"aal1"}}',false);
    SELECT public.driver_set_availability(true);
    SELECT set_config('request.jwt.claim.sub','{observer_id}',false);
    SELECT set_config('request.jwt.claims','{{"sub":"{observer_id}","role":"authenticated","aal":"aal1"}}',false);
    SELECT public.driver_set_availability(true);
    """
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", race_online_sql],
        check=True, capture_output=True, text=True, timeout=20
    )

    # Refresh the disposable fixtures' presence timestamp after document review.
    # The review workflow can take long enough for the original seeded location
    # to exceed the real 90-second freshness window. Keep the live offer guard
    # intact and provide a fresh location as an online driver would.
    race_presence_refresh_sql = f"""
    UPDATE public.driver_presence
    SET latitude=7.5, longitude=5.0, updated_at=now()
    WHERE driver_id IN ('{driver_id}','{observer_id}');
    """
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", race_presence_refresh_sql],
        check=True, capture_output=True, text=True, timeout=20
    )

    # Offer creation is driver-owned and eligibility-gated. Insert only after
    # MFA-protected review has approved each driver's identity, licence,
    # registration and insurance documents.
    race_offer_seed_sql = f"""
    SELECT set_config('request.jwt.claim.sub','{driver_id}',false);
    SELECT set_config('request.jwt.claims','{{"sub":"{driver_id}","role":"authenticated","aal":"aal1"}}',false);
    -- Refresh immediately before each real offer trigger checks the 90-second
    -- location window. Use clock_timestamp() so the value is current even
    -- when this SQL batch has spent time in earlier statements.
    INSERT INTO public.driver_presence(driver_id,latitude,longitude,updated_at)
    VALUES ('{driver_id}',7.5,5.0,clock_timestamp())
    ON CONFLICT (driver_id) DO UPDATE SET latitude=excluded.latitude,
      longitude=excluded.longitude,updated_at=excluded.updated_at;
    INSERT INTO public.driver_offers
      (id,booking_id,driver_id,offered_fare,vehicle_id,negotiation_enabled,negotiation_status)
    VALUES ('{race_offer_a}','{race_booking_id}','{driver_id}',1800,
      '{vehicle_id}',false,'none');
    SELECT set_config('request.jwt.claim.sub','{observer_id}',false);
    SELECT set_config('request.jwt.claims','{{"sub":"{observer_id}","role":"authenticated","aal":"aal1"}}',false);
    INSERT INTO public.driver_presence(driver_id,latitude,longitude,updated_at)
    VALUES ('{observer_id}',7.5,5.0,clock_timestamp())
    ON CONFLICT (driver_id) DO UPDATE SET latitude=excluded.latitude,
      longitude=excluded.longitude,updated_at=excluded.updated_at;
    INSERT INTO public.driver_offers
      (id,booking_id,driver_id,offered_fare,vehicle_id,negotiation_enabled,negotiation_status)
    VALUES ('{race_offer_b}','{race_booking_id}','{observer_id}',1900,
      '{race_vehicle_b_id}',false,'none');
    """
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", race_offer_seed_sql],
        check=True, capture_output=True, text=True, timeout=20
    )

    race_sql_a = (
        "BEGIN; SET LOCAL ROLE authenticated; "
        f"SELECT set_config('request.jwt.claim.sub','{passenger_id}',true); "
        f"SELECT set_config('request.jwt.claims','{{\"sub\":\"{passenger_id}\",\"role\":\"authenticated\",\"aal\":\"aal1\"}}',true); "
        f"SELECT public.customer_accept_driver_offer('{race_offer_a}'); COMMIT;"
    )
    race_sql_b = (
        "BEGIN; SET LOCAL ROLE authenticated; "
        f"SELECT set_config('request.jwt.claim.sub','{passenger_id}',true); "
        f"SELECT set_config('request.jwt.claims','{{\"sub\":\"{passenger_id}\",\"role\":\"authenticated\",\"aal\":\"aal1\"}}',true); "
        f"SELECT public.customer_accept_driver_offer('{race_offer_b}'); COMMIT;"
    )
    race_processes = [
        subprocess.Popen(
            ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", sql],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True
        )
        for sql in (race_sql_a, race_sql_b)
    ]
    race_results = [proc.communicate(timeout=25) + (proc.returncode,) for proc in race_processes]
    race_statuses = [result[2] for result in race_results]
    if sorted(race_statuses) != [0, 1]:
        fail("Integrated competing acceptance race expected exactly one winner; "
             + json.dumps([{"stdout": x[0][-500:], "stderr": x[1][-800:], "status": x[2]} for x in race_results]))
    race_assert_sql = f"""
    DO $race_check$
    DECLARE
      v_booking public.bookings%rowtype;
      v_accepted integer;
      v_rejected integer;
      v_expected_fare numeric;
    BEGIN
      SELECT * INTO v_booking FROM public.bookings WHERE id='{race_booking_id}';
      IF v_booking.status <> 'accepted' OR v_booking.driver_id NOT IN ('{driver_id}','{observer_id}') THEN
        RAISE EXCEPTION 'Integrated acceptance race left an invalid booking: %',v_booking;
      END IF;
      SELECT count(*) INTO v_accepted FROM public.driver_offers
        WHERE booking_id='{race_booking_id}' AND status='accepted';
      SELECT count(*) INTO v_rejected FROM public.driver_offers
        WHERE booking_id='{race_booking_id}' AND status='rejected';
      SELECT offered_fare INTO v_expected_fare FROM public.driver_offers
        WHERE booking_id='{race_booking_id}' AND driver_id=v_booking.driver_id;
      IF v_accepted<>1 OR v_rejected<>1 OR v_booking.agreed_fare IS DISTINCT FROM v_expected_fare THEN
        RAISE EXCEPTION 'Integrated race did not preserve one final driver-set fare: accepted %, rejected %, fare %, expected %',
          v_accepted,v_rejected,v_booking.agreed_fare,v_expected_fare;
      END IF;
      IF (SELECT is_available FROM public.drivers WHERE id=v_booking.driver_id) IS DISTINCT FROM false THEN
        RAISE EXCEPTION 'Winning driver was not taken offline after acceptance';
      END IF;
    END
    $race_check$;
    SELECT 'integrated Supabase two-session passenger acceptance race passed' AS result;
    """
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", race_assert_sql],
        check=True, capture_output=True, text=True, timeout=20
    )
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "DROP TRIGGER IF EXISTS fixture_delay_integrated_acceptance ON public.bookings; "
         "DROP FUNCTION IF EXISTS public.fixture_delay_integrated_acceptance();"],
        check=True, capture_output=True, text=True, timeout=20
    )
    print("PASS: real integrated-schema passenger acceptance race serialized two independent authenticated sessions; one final driver-set fare won")


    # Remove the synthetic object and users from the local disposable stack.
    request(
        "DELETE", f"{api}/storage/v1/object/driver-documents",
        {**service_headers}, {"prefixes": [object_path, *race_object_paths["driver-documents"]]}, expected={200}
    )
    request(
        "DELETE", f"{api}/storage/v1/object/vehicle-documents",
        {**service_headers}, {"prefixes": race_object_paths["vehicle-documents"]}, expected={200}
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
    # Remove synthetic reviewed documents while the synthetic administrator
    # still has an allow-listed AAL2 context. Auth-user deletion otherwise
    # cascades reviewed_by references and correctly trips the document-review
    # guard. This cleanup runs only in the disposable local database.
    cleanup_documents_sql = f"""
    SELECT set_config('request.jwt.claim.sub','{admin_id}',false);
    SELECT set_config('request.jwt.claims','{{"sub":"{admin_id}","role":"authenticated","aal":"aal2"}}',false);
    DELETE FROM public.driver_verification_documents
      WHERE driver_id IN ('{driver_id}','{observer_id}');
    DELETE FROM public.vehicle_verification_documents
      WHERE driver_id IN ('{driver_id}','{observer_id}');
    """
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", cleanup_documents_sql],
        check=True, capture_output=True, text=True, timeout=20
    )
    # With all reviewed synthetic documents removed through the authorised
    # admin context, the allow-list row can now be removed before Auth deletion.
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         f"DELETE FROM public.admin_users WHERE user_id='{admin_id}'"],
        check=True, capture_output=True, text=True, timeout=20
    )
    for role in ("admin", "driver", "other", "observer"):
        request(
            "DELETE", f"{api}/auth/v1/admin/users/{users[role]['id']}",
            service_headers, expected={200, 204}
        )
    subprocess.run(
        ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
         "DROP FUNCTION IF EXISTS public.ci_auth_context_probe()"],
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
