#!/usr/bin/env python3
"""End-to-end Express delivery tracking test against disposable local Supabase only."""
import base64
import json
import os
from pathlib import Path
import re
import subprocess
import urllib.error
import urllib.parse
import urllib.request
import uuid


def fail(message):
    raise SystemExit("FAIL: " + message)


def request(method, url, headers=None, body=None, expected=None):
    data = body
    headers = dict(headers or {})
    if isinstance(body, (dict, list)):
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=20) as response:
            status, payload = response.status, response.read()
    except urllib.error.HTTPError as exc:
        status, payload = exc.code, exc.read()
    if expected is not None and status not in expected:
        fail(f"{method} {urllib.parse.urlparse(url).path} returned HTTP {status}; expected {sorted(expected)}; body={payload[:500]!r}")
    try:
        parsed = json.loads(payload) if payload else {}
    except Exception:
        parsed = payload
    return status, parsed, payload


def validate_proof_path_binding():
    migration = (
        Path(__file__).resolve().parents[1]
        / "supabase/migrations/20261218010000_add_express_logistics_delivery_tracking.sql"
    ).read_text(encoding="utf-8")
    required = "pg_catalog.split_part(NEW.proof_object_path, '/', 1) <> NEW.booking_id::text"
    if required not in migration:
        fail("Delivery proof event must bind the private object to the same booking UUID folder")
    for policy in (
        'CREATE POLICY "Assigned drivers inspect unreferenced proof uploads"',
        'CREATE POLICY "Assigned drivers delete unreferenced proof uploads"',
        'AND NOT EXISTS (',
    ):
        if policy not in migration:
            fail(f"Missing narrow orphan-proof cleanup policy guard: {policy}")


def main():
    validate_proof_path_binding()
    status = subprocess.run(["supabase", "status", "-o", "env"], check=True,
                            capture_output=True, text=True, timeout=30).stdout
    values = {}
    for line in status.splitlines():
        match = re.match(r'^\s*(API_URL|ANON_KEY|SERVICE_ROLE_KEY)\s*=\s*["\']?(.*?)["\']?\s*$', line)
        if match:
            values[match.group(1)] = match.group(2)
    api, anon, service = (values.get(k) for k in ("API_URL", "ANON_KEY", "SERVICE_ROLE_KEY"))
    db_url = os.environ.get("LOCAL_DB_URL")
    if not all((api, anon, service, db_url)):
        fail("Local Supabase API keys or LOCAL_DB_URL are unavailable")
    api = api.rstrip("/")
    anon_headers = {"apikey": anon}
    service_headers = {"apikey": service, "Authorization": f"Bearer {service}"}
    tag = uuid.uuid4().hex[:10]
    password = "T!movo-Delivery-" + uuid.uuid4().hex + "aA9"
    users = {}
    booking_id = str(uuid.uuid4())
    proof_path = f"{booking_id}/{tag}-proof.png"
    logistics_lifecycle_booking_id = str(uuid.uuid4())
    logistics_proof_path = f"{logistics_lifecycle_booking_id}/{tag}-logistics-proof.png"
    image_bytes = base64.b64decode(
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jWQAAAABJRU5ErkJggg=="
    )
    try:
        # Recreate the same Auth -> profile hook used by TIMOVO in this disposable stack.
        subprocess.run(
            ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
             "DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users; "
             "CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users "
             "FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();"],
            check=True, capture_output=True, text=True, timeout=20
        )
        for role in ("passenger", "driver", "logistics_driver", "outsider"):
            email = f"delivery-{role}-{tag}@timovo.invalid"
            _, created, _ = request(
                "POST", f"{api}/auth/v1/admin/users", service_headers,
                {"email": email, "password": password, "email_confirm": True},
                expected={200, 201}
            )
            user_id = (created.get("user") or created).get("id")
            if not user_id:
                fail(f"Auth did not create the synthetic {role}")
            # Register the user for cleanup immediately after creation. Token
            # acquisition can fail independently, but must not orphan test users.
            users[role] = {"id": user_id, "token": None}
            _, session, _ = request(
                "POST", f"{api}/auth/v1/token?grant_type=password", anon_headers,
                {"email": email, "password": password}, expected={200}
            )
            users[role]["token"] = session["access_token"]

        passenger_id, driver_id = users["passenger"]["id"], users["driver"]["id"]
        logistics_driver_id = users["logistics_driver"]["id"]
        fixture_sql = f"""
        BEGIN;
        ALTER TABLE public.drivers DISABLE TRIGGER USER;
        INSERT INTO public.drivers
          (id,verification_status,is_available,vehicle_arrangement,operating_state,operating_city)
        VALUES ('{driver_id}','pending',false,'no_vehicle','Ekiti','Igbara-Odo')
        ON CONFLICT (id) DO NOTHING;
        INSERT INTO public.drivers
          (id,verification_status,is_available,vehicle_arrangement,operating_state,operating_city)
        VALUES ('{logistics_driver_id}','pending',false,'no_vehicle','Ekiti','Igbara-Odo')
        ON CONFLICT (id) DO NOTHING;
        ALTER TABLE public.drivers ENABLE TRIGGER USER;
        ALTER TABLE public.bookings DISABLE TRIGGER USER;
        INSERT INTO public.bookings
          (id,customer_id,driver_id,service_type,pickup,destination,city,state,
           vehicle_type,customer_offer,status,scheduled_at,journey_type,
           recipient_name,recipient_phone,package_description,package_category,
           delivery_status)
        VALUES
          ('{booking_id}','{passenger_id}','{driver_id}','express',
           'CI pickup','CI destination','Igbara-Odo','Ekiti','motorcycle',
           1500,'accepted',NULL,'local','TIMOVO Test Recipient','08012345678',
           'Synthetic parcel for isolated delivery test','parcel','awaiting_pickup');
        INSERT INTO public.bookings
          (id,customer_id,driver_id,service_type,pickup,destination,city,state,
           vehicle_type,customer_offer,status,scheduled_at,journey_type,
           recipient_name,recipient_phone,package_description,package_category,
           delivery_status)
        VALUES
          ('{logistics_lifecycle_booking_id}','{passenger_id}','{logistics_driver_id}','logistics',
           'CI logistics pickup','CI logistics destination','Igbara-Odo','Ekiti','van',
           2500,'accepted',NULL,'local','TIMOVO Logistics Recipient','08012345678',
           'Synthetic logistics consignment for isolated delivery test','commercial_goods','awaiting_pickup');
        ALTER TABLE public.bookings ENABLE TRIGGER USER;
        COMMIT;
        """
        subprocess.run(["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c", fixture_sql],
                       check=True, capture_output=True, text=True, timeout=30)

        # A hostile passenger must not be able to forge a completed delivery
        # in the initial INSERT payload. The BEFORE INSERT trigger always resets
        # courier bookings to awaiting_pickup, regardless of client-supplied status.
        forged_booking_id = str(uuid.uuid4())
        # Exercise the same PostgREST + JWT + RLS path used by the app.
        # A direct SQL SET ROLE/claim simulation can differ from PostgREST's
        # request context and produced a misleading RLS setup failure.
        forged_headers = {
            "apikey": anon,
            "Authorization": f"Bearer {users['passenger']['token']}",
            # Avoid coupling INSERT permission to passenger SELECT visibility.
            # Inspect the synthetic row separately with the local service role.
            "Prefer": "return=minimal",
        }
        request(
            "POST", f"{api}/rest/v1/bookings", forged_headers,
            {
                "id": forged_booking_id,
                "customer_id": passenger_id,
                "service_type": "express",
                "pickup": "CI forged pickup",
                "destination": "CI forged destination",
                "city": "Igbara-Odo",
                "state": "Ekiti",
                "vehicle_type": "motorcycle",
                "customer_offer": 1500,
                "status": "pending",
                "journey_type": "local",
                "recipient_name": "TIMOVO Test Recipient",
                "recipient_phone": "08012345678",
                "package_description": "Synthetic forged-status test parcel",
                "package_category": "parcel",
                "delivery_status": "delivered",
            },
            expected={201}
        )
        _, forged_rows, _ = request(
            "GET", f"{api}/rest/v1/bookings?id=eq.{forged_booking_id}&select=delivery_status",
            service_headers, expected={200}
        )
        if not isinstance(forged_rows, list) or len(forged_rows) != 1 or forged_rows[0].get("delivery_status") != "awaiting_pickup":
            fail(f"New courier booking accepted a forged initial delivery status: {forged_rows!r}")
        request(
            "DELETE", f"{api}/rest/v1/bookings?id=eq.{forged_booking_id}",
            service_headers, expected={200, 204}
        )
        print("PASS: PostgREST passenger bookings cannot forge an initial delivery status")

        # Logistics bookings use the same server-enforced initial milestone.
        logistics_booking_id = str(uuid.uuid4())
        request(
            "POST", f"{api}/rest/v1/bookings", forged_headers,
            {
                "id": logistics_booking_id,
                "customer_id": passenger_id,
                "service_type": "logistics",
                "pickup": "CI logistics pickup",
                "destination": "CI logistics destination",
                "city": "Igbara-Odo",
                "state": "Ekiti",
                "vehicle_type": "van",
                "customer_offer": 2500,
                "status": "pending",
                "journey_type": "local",
                "recipient_name": "TIMOVO Logistics Recipient",
                "recipient_phone": "08012345678",
                "package_description": "Synthetic logistics test consignment",
                "package_category": "commercial_goods",
                "delivery_status": "delivered",
            },
            expected={201}
        )
        _, logistics_rows, _ = request(
            "GET", f"{api}/rest/v1/bookings?id=eq.{logistics_booking_id}&select=delivery_status",
            service_headers, expected={200}
        )
        if (not isinstance(logistics_rows, list) or len(logistics_rows) != 1
                or logistics_rows[0].get("delivery_status") != "awaiting_pickup"):
            fail(f"Logistics booking accepted a forged initial delivery status: {logistics_rows!r}")
        request(
            "DELETE", f"{api}/rest/v1/bookings?id=eq.{logistics_booking_id}",
            service_headers, expected={200, 204}
        )
        print("PASS: Logistics bookings also start at awaiting_pickup despite forged client status")

        driver_headers = {"apikey": anon, "Authorization": f"Bearer {users['driver']['token']}"}
        passenger_headers = {"apikey": anon, "Authorization": f"Bearer {users['passenger']['token']}"}
        outsider_headers = {"apikey": anon, "Authorization": f"Bearer {users['outsider']['token']}"}

        # Clients must not bypass the event ledger by PATCHing the booking row.
        # Only the SECURITY DEFINER event trigger may advance delivery_status.
        for headers, label in (
            (driver_headers, "Assigned driver"),
            (passenger_headers, "Passenger"),
        ):
            status, payload, _ = request(
                "PATCH", f"{api}/rest/v1/bookings?id=eq.{booking_id}",
                {**headers, "Prefer": "return=representation"},
                {"delivery_status": "delivered"},
                expected={200, 400, 401, 403}
            )
            if status == 200 and payload:
                fail(f"{label} directly changed delivery_status: {payload!r}")
            print(f"PASS: {label} direct update was denied (HTTP {status}; empty RLS result is allowed)")

        _, initial_booking, _ = request(
            "GET", f"{api}/rest/v1/bookings?id=eq.{booking_id}&select=delivery_status",
            passenger_headers, expected={200}
        )
        if not isinstance(initial_booking, list) or initial_booking[0].get("delivery_status") != "awaiting_pickup":
            fail("A direct client update bypassed the delivery event workflow")

        def assert_event_write_denied(headers, actor_id, label):
            # Only the assigned driver may create events, and actor_id must match
            # the authenticated user. Postgres RAISE EXCEPTION is surfaced by
            # PostgREST as HTTP 400 (P0001), while RLS may return 401/403.
            status, payload, _ = request(
                "POST", f"{api}/rest/v1/delivery_tracking_events",
                {**headers, "Prefer": "return=representation"},
                {"booking_id": booking_id, "actor_id": actor_id,
                 "event_type": "picked_up", "note": ""},
                expected={400, 401, 403}
            )
            if status == 400 and (
                not isinstance(payload, dict)
                or payload.get("code") != "P0001"
                or payload.get("message") != "Only the assigned driver can update an active delivery"
            ):
                fail(f"{label} was rejected for an unexpected reason: {payload!r}")
            print(f"PASS: {label} cannot write delivery tracking events")

        assert_event_write_denied(passenger_headers, passenger_id, "Passenger")
        assert_event_write_denied(outsider_headers, users["outsider"]["id"], "Unrelated user")
        assert_event_write_denied(outsider_headers, driver_id, "Unrelated user spoofing the assigned driver")

        def assert_driver_event_rejected(event_type, note, expected_message):
            status, payload, _ = request(
                "POST", f"{api}/rest/v1/delivery_tracking_events",
                {**driver_headers, "Prefer": "return=representation"},
                {"booking_id": booking_id, "actor_id": driver_id,
                 "event_type": event_type, "note": note},
                expected={400}
            )
            if (not isinstance(payload, dict) or payload.get("code") != "P0001"
                    or payload.get("message") != expected_message):
                fail(f"Invalid driver event {event_type!r} was rejected for an unexpected reason: {payload!r}")
            print(f"PASS: driver event {event_type} rejected by delivery rules")

        # Reject invalid transitions and incomplete proof/attempt details before the happy path.
        assert_driver_event_rejected(
            "in_transit", "", "Invalid delivery tracking transition from awaiting_pickup using in_transit"
        )
        assert_driver_event_rejected(
            "delivery_attempted", "", "A note is required for an attempted or unsuccessful delivery"
        )
        assert_driver_event_rejected(
            "delivered", "", "A proof-of-delivery image is required before marking a parcel delivered"
        )

        # Only the driver assigned to this exact booking may upload its proof.
        for headers, label in (
            (outsider_headers, "Unrelated user"),
            ({"apikey": anon, "Authorization": "Bearer " + users["logistics_driver"]["token"]},
             "Driver assigned to a different Logistics booking"),
        ):
            request(
                "POST", f"{api}/storage/v1/object/delivery-proof/{proof_path}",
                {**headers, "Content-Type": "image/png", "x-upsert": "false"},
                image_bytes, expected={400, 403}
            )
            print(f"PASS: {label} cannot upload proof for this Express booking")

        # The assigned driver may inspect their own unreferenced upload for cleanup;
        # passengers must not receive a signed proof URL until a delivered event references it.
        request("POST", f"{api}/storage/v1/object/delivery-proof/{proof_path}",
                {**driver_headers, "Content-Type": "image/png", "x-upsert": "false"},
                image_bytes, expected={200})
        request(
            "POST", f"{api}/storage/v1/object/sign/delivery-proof/{proof_path}",
            passenger_headers, {"expiresIn": 300}, expected={400, 403}
        )
        _, driver_premature_sign, _ = request(
            "POST", f"{api}/storage/v1/object/sign/delivery-proof/{proof_path}",
            driver_headers, {"expiresIn": 300}, expected={200}
        )
        if not (driver_premature_sign.get("signedURL") or driver_premature_sign.get("signedUrl")):
            fail("Assigned driver could not inspect their own unreferenced proof upload")
        print("PASS: passenger proof access is denied before delivery; assigned driver can inspect own upload")

        # A driver may remove only an unreferenced proof upload for their own
        # active booking. Passengers and unrelated users cannot remove it.
        orphan_proof_path = f"{booking_id}/{tag}-orphan.png"
        request(
            "POST", f"{api}/storage/v1/object/delivery-proof/{orphan_proof_path}",
            {**driver_headers, "Content-Type": "image/png", "x-upsert": "false"},
            image_bytes, expected={200}
        )
        for headers, label in (
            (passenger_headers, "Passenger"),
            (outsider_headers, "Unrelated user"),
        ):
            status, payload, _ = request(
                "DELETE", f"{api}/storage/v1/object/delivery-proof",
                headers, {"prefixes": [orphan_proof_path]}, expected={200, 400, 403}
            )
            # Storage may return HTTP 200 with an empty array when RLS hides
            # the object from the caller. That is a denial, not a successful
            # deletion; a non-empty removal result would be a security failure.
            if status == 200 and (not isinstance(payload, list) or payload):
                fail(f"{label} unexpectedly deleted an unreferenced delivery proof: {payload!r}")
            print(f"PASS: {label} cannot delete an unreferenced delivery proof")
        request(
            "DELETE", f"{api}/storage/v1/object/delivery-proof",
            driver_headers, {"prefixes": [orphan_proof_path]}, expected={200}
        )
        print("PASS: assigned driver can clean up an unreferenced proof for their active booking")

        # Prepare a second, genuinely existing proof object under its own booking
        # before testing the Express event trigger. The Logistics driver's JWT
        # and matching booking folder satisfy Storage RLS; only cross-booking
        # attachment should fail.
        logistics_driver_headers = {
            "apikey": anon,
            "Authorization": "Bearer " + users["logistics_driver"]["token"],
        }
        request(
            "POST", f"{api}/storage/v1/object/delivery-proof/{logistics_proof_path}",
            {**logistics_driver_headers, "Content-Type": "image/png", "x-upsert": "false"},
            image_bytes, expected={200}
        )

        def add_event(event_type, proof=None):
            payload = {"booking_id": booking_id, "actor_id": driver_id,
                       "event_type": event_type, "note": ""}
            if proof:
                payload["proof_object_path"] = proof
            request("POST", f"{api}/rest/v1/delivery_tracking_events",
                    {**driver_headers, "Prefer": "return=representation"},
                    payload, expected={201})

        add_event("picked_up")
        add_event("in_transit")

        # The foreign proof object exists and is valid, but belongs to the
        # Logistics booking. Attempt the forbidden attachment while the Express
        # booking is in a valid pre-delivery state, so the failure proves the
        # booking-folder binding rather than an unrelated transition rule.
        _, cross_booking_error, _ = request(
            "POST", f"{api}/rest/v1/delivery_tracking_events",
            {**driver_headers, "Prefer": "return=representation"},
            {"booking_id": booking_id, "actor_id": driver_id,
             "event_type": "delivered", "note": "",
             "proof_object_path": logistics_proof_path},
            expected={400}
        )
        if (not isinstance(cross_booking_error, dict)
                or cross_booking_error.get("code") != "P0001"
                or cross_booking_error.get("message")
                != "The proof-of-delivery file could not be verified for this booking"):
            fail(f"Cross-booking delivery proof was rejected for an unexpected reason: {cross_booking_error!r}")
        _, unchanged, _ = request(
            "GET", f"{api}/rest/v1/bookings?id=eq.{booking_id}&select=delivery_status",
            passenger_headers, expected={200}
        )
        if not isinstance(unchanged, list) or len(unchanged) != 1 or unchanged[0].get("delivery_status") != "in_transit":
            fail(f"Rejected cross-booking proof changed the Express booking state: {unchanged!r}")
        print("PASS: assigned driver cannot attach another booking's existing proof; rejected event leaves state unchanged")

        # A failed first attempt can be followed by a resumed route and a later handover.
        request("POST", f"{api}/rest/v1/delivery_tracking_events",
                {**driver_headers, "Prefer": "return=representation"},
                {"booking_id": booking_id, "actor_id": driver_id,
                 "event_type": "delivery_attempted", "note": "Recipient was temporarily unavailable"},
                expected={201})
        add_event("in_transit")
        add_event("delivered", proof_path)

        _, booking, _ = request(
            "GET", f"{api}/rest/v1/bookings?id=eq.{booking_id}&select=id,delivery_status",
            passenger_headers, expected={200}
        )
        if not isinstance(booking, list) or len(booking) != 1 or booking[0].get("delivery_status") != "delivered":
            fail("Passenger did not observe the final delivered booking status")

        _, events, _ = request(
            "GET", f"{api}/rest/v1/delivery_tracking_events?booking_id=eq.{booking_id}&select=event_type,proof_object_path&order=created_at.asc",
            passenger_headers, expected={200}
        )
        if [e.get("event_type") for e in events] != ["picked_up", "in_transit", "delivery_attempted", "in_transit", "delivered"]:
            fail("Passenger did not receive the complete ordered delivery timeline")
        if events[-1].get("proof_object_path") != proof_path:
            fail("Delivered event does not reference the uploaded private proof object")
        status, payload, _ = request(
            "DELETE", f"{api}/storage/v1/object/delivery-proof",
            driver_headers, {"prefixes": [proof_path]}, expected={200, 400, 403}
        )
        # Storage may return HTTP 200 with an empty array when RLS hides a
        # referenced object. Only an empty result counts as a denied deletion.
        if status == 200 and (not isinstance(payload, list) or payload):
            fail(f"Assigned driver unexpectedly deleted proof referenced by a delivery event: {payload!r}")
        print("PASS: assigned driver cannot delete proof already referenced by a delivery event")

        _, signed, _ = request(
            "POST", f"{api}/storage/v1/object/sign/delivery-proof/{proof_path}",
            passenger_headers, {"expiresIn": 300}, expected={200}
        )
        signed_url = signed.get("signedURL") or signed.get("signedUrl")
        if not signed_url:
            fail("Passenger could not obtain a temporary signed URL after delivery")
        _, outsider_events, _ = request(
            "GET", f"{api}/rest/v1/delivery_tracking_events?booking_id=eq.{booking_id}&select=id",
            outsider_headers, expected={200}
        )
        if outsider_events != []:
            fail("Unrelated user could read the delivery timeline")
        request("POST", f"{api}/storage/v1/object/sign/delivery-proof/{proof_path}",
                outsider_headers, {"expiresIn": 300}, expected={400, 403})
        print("PASS: isolated Express delivery lifecycle (pickup -> transit -> delivered), "
              "private proof upload, pre-delivery denial, passenger timeline and post-delivery "
              "temporary proof access; unrelated user denied")

        # Exercise Logistics with its own assigned driver; one active trip per driver.
        request(
            "POST", f"{api}/storage/v1/object/sign/delivery-proof/{logistics_proof_path}",
            passenger_headers, {"expiresIn": 300}, expected={400, 403}
        )
        for event_type, note, proof in (
            ("picked_up", "", None),
            ("in_transit", "", None),
            ("delivered", "", logistics_proof_path),
        ):
            logistics_event = {
                "booking_id": logistics_lifecycle_booking_id,
                "actor_id": logistics_driver_id,
                "event_type": event_type,
                "note": note,
            }
            if proof:
                logistics_event["proof_object_path"] = proof
            request(
                "POST", f"{api}/rest/v1/delivery_tracking_events",
                {**logistics_driver_headers, "Prefer": "return=representation"},
                logistics_event, expected={201}
            )
        _, logistics_booking, _ = request(
            "GET", f"{api}/rest/v1/bookings?id=eq.{logistics_lifecycle_booking_id}&select=id,delivery_status",
            passenger_headers, expected={200}
        )
        if (not isinstance(logistics_booking, list) or len(logistics_booking) != 1
                or logistics_booking[0].get("delivery_status") != "delivered"):
            fail("Passenger did not observe the final delivered Logistics booking status")
        _, logistics_events, _ = request(
            "GET", f"{api}/rest/v1/delivery_tracking_events?booking_id=eq.{logistics_lifecycle_booking_id}&select=event_type,proof_object_path&order=created_at.asc",
            passenger_headers, expected={200}
        )
        if [e.get("event_type") for e in logistics_events] != ["picked_up", "in_transit", "delivered"]:
            fail("Passenger did not receive the complete ordered Logistics timeline")
        if logistics_events[-1].get("proof_object_path") != logistics_proof_path:
            fail("Delivered Logistics event does not reference the uploaded private proof object")
        _, logistics_signed, _ = request(
            "POST", f"{api}/storage/v1/object/sign/delivery-proof/{logistics_proof_path}",
            passenger_headers, {"expiresIn": 300}, expected={200}
        )
        if not (logistics_signed.get("signedURL") or logistics_signed.get("signedUrl")):
            fail("Passenger could not obtain a temporary Logistics proof URL after delivery")
        _, outsider_logistics_events, _ = request(
            "GET", f"{api}/rest/v1/delivery_tracking_events?booking_id=eq.{logistics_lifecycle_booking_id}&select=id",
            outsider_headers, expected={200}
        )
        if outsider_logistics_events != []:
            fail("Unrelated user could read the Logistics delivery timeline")
        request(
            "POST", f"{api}/storage/v1/object/sign/delivery-proof/{logistics_proof_path}",
            outsider_headers, {"expiresIn": 300}, expected={400, 403}
        )
        print("PASS: isolated Logistics delivery lifecycle (pickup -> transit -> delivered), "
              "private proof upload, pre-delivery denial, passenger timeline and post-delivery "
              "temporary proof access; unrelated user denied")
    finally:
        # Cleanup is limited to this disposable local Supabase stack.
        if users:
            try:
                request("DELETE", f"{api}/storage/v1/object/delivery-proof",
                        service_headers, {"prefixes": [proof_path, logistics_proof_path]}, expected={200})
            except Exception:
                pass
            if booking_id:
                subprocess.run(
                    ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-c",
                     f"DELETE FROM public.bookings WHERE id IN ('{booking_id}','{logistics_lifecycle_booking_id}'); "
                     f"DELETE FROM public.drivers WHERE id IN ({','.join(repr(u['id']) for role,u in users.items() if role in ('driver','logistics_driver'))});"],
                    check=False, capture_output=True, text=True, timeout=20
                )
            for user in users.values():
                request("DELETE", f"{api}/auth/v1/admin/users/{user['id']}",
                        service_headers, expected={200, 204})


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as exc:
        detail = (exc.stderr or exc.stdout or "").strip()
        fail(f"local delivery integration command failed ({exc.returncode}): {detail[-1200:]}")
