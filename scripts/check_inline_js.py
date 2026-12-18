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

        pwa_checks = {
            "service worker registers on secure origins": 'navigator.serviceWorker.register("./sw.js",{scope:"./"})',
            "service worker registration waits for page load": 'window.addEventListener("load",()=>',
        }
        for label, marker in pwa_checks.items():
            if marker not in html_source:
                raise SystemExit(f"FAIL: missing {label}")
            print(f"PASS: {label}")
        if "Notification.requestPermission" in html_source:
            raise SystemExit("FAIL: service worker registration must not prompt for notification permission")
        print("PASS: service worker registration does not prompt for notification permission")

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


def check_service_worker():
    worker_path = Path("sw.js")
    if not worker_path.exists():
        raise SystemExit("FAIL: sw.js is missing")
    source = worker_path.read_text(encoding="utf-8")
    required = {
        "versioned cache was advanced": "timovo-prototype-v9",
        "push event receiver exists": "self.addEventListener('push'",
        "notification display uses the service worker registration": "self.registration.showNotification(message.title,options)",
        "notification click handler exists": "self.addEventListener('notificationclick'",
        "notification click only focuses same-origin app windows": 'new URL(client.url).origin===self.location.origin',
        "notification click opens only the app root": 'self.clients.openWindow("./")',
        "lock-screen text comes from fixed local templates": "const messages={",
        "push event types are allow-listed": "Object.prototype.hasOwnProperty.call(messages,payload.type)",
        "server-supplied free text is not rendered": "body:message.body",
        "notification tags use the safe event category": 'tag:"timovo-"+type',
    }
    for label, marker in required.items():
        if marker not in source:
            raise SystemExit("FAIL: service worker " + label)
        print("PASS: service worker " + label)


def main():
    check_service_worker()
    html_paths = [Path(value) for value in sys.argv[1:]] or [Path("index.html")]
    for html_path in html_paths:
        result = check_file(html_path)
        if result:
            return result
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
