#!/usr/bin/env python3
"""Syntax-check inline JavaScript blocks in TIMOVO HTML pages with Node.js."""
from html.parser import HTMLParser
from pathlib import Path
import subprocess
import sys
import tempfile


class InlineScriptParser(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=False)
        self.scripts = []
        self.ids = []
        self._current = None

    def handle_starttag(self, tag, attrs):
        attributes = dict(attrs)
        if attributes.get("id"):
            self.ids.append(attributes["id"])
        if tag.lower() == "script":
            self._current = [] if "src" not in attributes else None

    def handle_data(self, data):
        if self._current is not None:
            self._current.append(data)

    def handle_endtag(self, tag):
        if tag.lower() == "script" and self._current is not None:
            self.scripts.append("".join(self._current))
            self._current = None


def check_file(html_path):
    html_source = html_path.read_text(encoding="utf-8")
    is_main_app = html_path.name == "index.html"

    if is_main_app:
        for required in (
            'accept=".pdf,.jpg,.jpeg,.png,.heic,.heif,application/pdf,image/jpeg,image/png,image/heic,image/heif"',
            '"image/heic":"heic"',
            '"image/heif":"heif"',
        ):
            if required not in html_source:
                raise SystemExit("FAIL: missing mobile document-upload support: " + required)
        print("PASS: driver and vehicle document inputs support iPhone HEIC/HEIF")

        # Guard the complete profile persistence path against regressions:
        # a successful-looking local UI update must correspond to a user-scoped
        # database write whose returned row is checked, then reloaded on sign-in.
        profile_load_start = html_source.find("async function loadProfile(){")
        profile_load_end = html_source.find("async function loadCommunicationPreferences(){", profile_load_start)
        if profile_load_start < 0 or profile_load_end < 0:
            raise SystemExit("FAIL: profile load/restore function is missing")
        profile_load = html_source[profile_load_start:profile_load_end]
        for label, marker in {
            "profile reload reads persisted database fields": 'db.from("profiles").select("full_name,phone,avatar_url").eq("id",expectedUserId).maybeSingle()',
            "profile reload falls back to authenticated metadata": "profileUser.user_metadata",
        }.items():
            if marker not in profile_load:
                raise SystemExit("FAIL: " + label)
            print("PASS: " + label)

        profile_save_start = html_source.find('document.getElementById("saveProfile").addEventListener("click",async()=>{')
        profile_save_end = html_source.find("async function sendPasswordReset(){", profile_save_start)
        if profile_save_start < 0 or profile_save_end < 0:
            raise SystemExit("FAIL: profile save handler is missing")
        profile_save = html_source[profile_save_start:profile_save_end]
        if "db.auth.updateUser({data:{full_name:savedProfile.full_name||full_name,phone:savedProfile.phone||normalizedPhone,avatar_url:currentProfileAvatarUrl}})" in profile_save:
            raise SystemExit("FAIL: profile save must not emit a competing Auth metadata update")
        print("PASS: profile save does not emit a competing Auth metadata update")

        for label, marker in {
            "profile save confirms the authenticated user": "authResult.data?.user?.id!==profileUserId",
            "profile save writes fields to the signed-in user's row": 'db.from("profiles").update({full_name,phone:normalizedPhone,avatar_url:avatarUrl,updated_at:new Date().toISOString()}).eq("id",profileUserId)',
            "profile save requests the persisted row": '.select("id,full_name,phone,avatar_url").maybeSingle()',
            "profile save rejects an unconfirmed database write": "if(!savedProfile||savedProfile.id!==profileUserId)",
        }.items():
            if marker not in profile_save:
                raise SystemExit("FAIL: " + label)
            print("PASS: " + label)

        photo_start = html_source.find('document.getElementById("profilePhoto").addEventListener("change"')
        photo_end = html_source.find('document.getElementById("saveProfile").addEventListener("click"', photo_start)
        if photo_start < 0 or photo_end < 0:
            raise SystemExit("FAIL: profile photo upload handler is missing")
        photo_upload = html_source[photo_start:photo_end]
        if 'db.from("profiles")' not in photo_upload or '.update({avatar_url:data.publicUrl' not in photo_upload or '.select("id,avatar_url").maybeSingle()' not in photo_upload:
            raise SystemExit("FAIL: profile photo upload must persist and confirm avatar_url in the user's profile row")
        print("PASS: profile photo upload persists and confirms the saved avatar URL")

        onboarding_safety_checks = {
            "new driver applications start pending": 'verification_status: "pending"',
            "new driver applications start offline": "is_available: false",
            "driver fare submission uses the guarded database RPC": 'db.rpc("driver_submit_fare_offer"',
            "passenger offer acceptance uses the guarded database RPC": 'db.rpc("customer_accept_driver_offer"',
        }
        for label, marker in onboarding_safety_checks.items():
            if marker not in html_source:
                raise SystemExit(f"FAIL: missing {label} in {html_path}")
            print(f"PASS: {label}")

        presence_checks = {
            "driver location watcher": "navigator.geolocation.watchPosition(timovoWriteDriverPresence",
            "stationary-driver heartbeat": "driverPresenceHeartbeatId=setInterval(refreshPresence,30000)",
            "immediate location refresh": "refreshPresence();",
            "heartbeat cleanup": "clearInterval(driverPresenceHeartbeatId)",
            "stop-sharing database cleanup": "from('driver_presence').delete()",
            "automatic page-exit watcher cleanup": "window.addEventListener('pagehide'",
        }
        for label, marker in presence_checks.items():
            if marker not in html_source:
                raise SystemExit(f"FAIL: missing {label} in {html_path}")
            print(f"PASS: {label} is wired")

    parser = InlineScriptParser()
    parser.feed(html_source)
    parser.close()

    duplicates = sorted({value for value in parser.ids if parser.ids.count(value) > 1})
    if duplicates:
        raise SystemExit("FAIL: duplicate HTML id(s): " + ", ".join(duplicates))
    print(f"PASS: {len(parser.ids)} unique static HTML id(s) in {html_path}")

    if not parser.scripts:
        raise SystemExit(f"FAIL: no inline JavaScript found in {html_path}")

    for index, source in enumerate(parser.scripts, start=1):
        with tempfile.NamedTemporaryFile("w", suffix=".js", encoding="utf-8") as handle:
            handle.write(source)
            handle.flush()
            result = subprocess.run(
                ["node", "--check", handle.name],
                text=True,
                capture_output=True,
                check=False,
            )
        if result.returncode:
            print(f"FAIL: inline script {index} in {html_path}")
            print(result.stdout, end="")
            print(result.stderr, end="")
            return result.returncode
        print(f"PASS: inline script {index} syntax is valid in {html_path}")

    print(f"PASS: checked {len(parser.scripts)} inline script(s) in {html_path}")
    return 0


def main():
    html_paths = [Path(value) for value in sys.argv[1:]] or [Path("index.html")]
    for html_path in html_paths:
        result = check_file(html_path)
        if result:
            return result
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
