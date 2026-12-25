#!/usr/bin/env python3
"""Real local Supabase Storage archive export/encrypt/delete/restore smoke test.

Uses only the disposable local Supabase stack and one synthetic private file.
No hosted project, customer object, or production Storage endpoint is accepted.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path
from urllib.parse import urlsplit

try:
    from scripts.backup_supabase_storage import StorageExporter
    from scripts.restore_supabase_storage import restore_archive
    from scripts.verify_storage_backup import verify_archive
except ImportError:
    from backup_supabase_storage import StorageExporter
    from restore_supabase_storage import restore_archive
    from verify_storage_backup import verify_archive


LOOPBACK = {"127.0.0.1", "localhost", "::1"}


def fail(message):
    raise RuntimeError(message)


def run_private(command, timeout=120):
    result = subprocess.run(command, capture_output=True, text=True, timeout=timeout)
    if result.returncode:
        fail("Local Storage archive command failed (" + Path(command[0]).name + ")")
    return result.stdout.strip()


def local_credentials():
    status = run_private(["supabase", "status", "-o", "env"], timeout=45)
    values = {}
    for line in status.splitlines():
        match = re.match(r'^\s*(API_URL|ANON_KEY|SERVICE_ROLE_KEY)\s*=\s*["\']?(.*?)["\']?\s*$', line)
        if match:
            values[match.group(1)] = match.group(2)
    api, anon, service = (values.get(k) for k in ("API_URL", "ANON_KEY", "SERVICE_ROLE_KEY"))
    if not all((api, anon, service)):
        fail("Local Supabase status did not return API URL and local keys")
    parsed = urlsplit(api)
    if parsed.scheme != "http" or (parsed.hostname or "").lower() not in LOOPBACK:
        fail("Storage archive test is restricted to a loopback Supabase API")
    return api.rstrip("/"), anon, service


def request(method, url, api_key, bearer=None, body=None, content_type="application/json", expected=(200, 201)):
    headers = {"apikey": api_key}
    if bearer:
        headers["Authorization"] = "Bearer " + bearer
    data = body
    if isinstance(body, (dict, list)):
        data = json.dumps(body).encode("utf-8")
    if data is not None:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=60) as response:
            status, raw = response.status, response.read()
    except urllib.error.HTTPError as exc:
        status, raw = exc.code, exc.read()
    if status not in expected:
        fail("Local Storage API request failed at " + urllib.parse.urlparse(url).path + " (HTTP " + str(status) + ")")
    return status, raw


def main():
    api, anon, service = local_credentials()
    gpg = shutil.which("gpg")
    if not gpg:
        fail("GnuPG is required for the encrypted Storage archive drill")

    bucket_id = "timovo-archive-" + uuid.uuid4().hex[:12]
    object_path = "synthetic/restore-proof.txt"
    payload = b"TIMOVO synthetic private Storage archive restore proof"
    bucket_created = False
    with tempfile.TemporaryDirectory(prefix="timovo-storage-archive-") as temp:
        root = Path(temp)
        plain = root / "storage.tar.gz"
        encrypted = root / "storage.tar.gz.gpg"
        decrypted = root / "storage-restored.tar.gz"
        passfile = root / "gpg-passphrase"
        passphrase = uuid.uuid4().hex + uuid.uuid4().hex
        passfile.write_text(passphrase, encoding="utf-8")
        passfile.chmod(0o600)

        try:
            request(
                "POST", api + "/storage/v1/bucket", service, service,
                {"id": bucket_id, "name": bucket_id, "public": False,
                 "file_size_limit": 5242880, "allowed_mime_types": ["text/plain"]},
                expected=(200, 201)
            )
            bucket_created = True
            encoded_path = "/".join(urllib.parse.quote(part, safe="") for part in object_path.split("/"))
            request(
                "POST", api + "/storage/v1/object/" + bucket_id + "/" + encoded_path,
                service, service, payload, content_type="text/plain", expected=(200, 201)
            )

            StorageExporter(api, service).export(plain)
            verified = verify_archive(plain)
            if verified["objects"] < 1:
                fail("Storage export did not capture the synthetic object")
            run_private([
                gpg, "--batch", "--yes", "--pinentry-mode", "loopback",
                "--passphrase-file", str(passfile), "--symmetric",
                "--cipher-algo", "AES256", "--output", str(encrypted), str(plain)
            ])
            run_private([
                gpg, "--batch", "--quiet", "--pinentry-mode", "loopback",
                "--passphrase-file", str(passfile), "--output", str(decrypted),
                "--decrypt", str(encrypted)
            ])
            if plain.read_bytes() != decrypted.read_bytes():
                fail("Encrypted Storage archive did not decrypt byte-for-byte")

            request(
                "DELETE", api + "/storage/v1/object/" + bucket_id,
                service, service, {"prefixes": [object_path]}, expected=(200,)
            )
            request(
                "DELETE", api + "/storage/v1/bucket/" + bucket_id,
                service, service, expected=(200, 204)
            )
            bucket_created = False

            result = restore_archive(decrypted, api, service, "YES")
            if result["objects"] < 1:
                fail("Storage archive restore did not recreate its synthetic object")
            buckets = json.loads(request(
                "GET", api + "/storage/v1/bucket", service, service, expected=(200,)
            )[1].decode("utf-8"))
            restored_bucket = next((b for b in buckets if b.get("id") == bucket_id), None)
            if not restored_bucket or restored_bucket.get("public") is not False:
                fail("Restored Storage bucket is missing or no longer private")
            restored_object = request(
                "GET", api + "/storage/v1/object/" + bucket_id + "/" + encoded_path,
                service, service, expected=(200,)
            )[1]
            if restored_object != payload:
                fail("Restored Storage object bytes do not match the synthetic source")

            anonymous_status, _ = request(
                "GET", api + "/storage/v1/object/" + bucket_id + "/" + encoded_path,
                anon, expected=(400, 401, 403, 404)
            )
            if anonymous_status == 200:
                fail("Anonymous access unexpectedly downloaded a private restored object")
            print("PASS: local Storage bucket and object exported, AES-256 encrypted, deleted, restored from the archive, hash-verified, and private access remained denied")

        finally:
            if bucket_created:
                try:
                    request(
                        "DELETE", api + "/storage/v1/object/" + bucket_id,
                        service, service, {"prefixes": [object_path]}, expected=(200, 404)
                    )
                except Exception:
                    pass
                try:
                    request(
                        "DELETE", api + "/storage/v1/bucket/" + bucket_id,
                        service, service, expected=(200, 204, 404)
                    )
                except Exception:
                    pass
            elif bucket_id:
                try:
                    request(
                        "DELETE", api + "/storage/v1/object/" + bucket_id,
                        service, service, {"prefixes": [object_path]}, expected=(200, 404)
                    )
                    request(
                        "DELETE", api + "/storage/v1/bucket/" + bucket_id,
                        service, service, expected=(200, 204, 404)
                    )
                except Exception:
                    pass


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print("Local Storage archive restore drill failed: " + str(exc), file=sys.stderr)
        raise SystemExit(1)
