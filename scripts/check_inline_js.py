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

        onboarding_safety_checks = {
            "new driver applications start pending": 'verification_status: "pending"',
            "new driver applications start offline": "is_available: false",
            "driver fare submission uses the quote-enforced database RPC": 'db.rpc("driver_submit_fare_offer_with_quote"',
            "passenger offer acceptance uses the guarded database RPC": 'db.rpc("customer_accept_driver_offer"',
        }
        for label, marker in onboarding_safety_checks.items():
            if marker not in html_source:
                raise SystemExit(f"FAIL: missing {label} in {html_path}")
            print(f"PASS: {label}")

        passenger_acceptance_checks = {
            "passenger acceptance requires a positive quoted fare": "Number(offer.offered_fare)",
            "passenger acceptance requires a vehicle registration plate": 'String(vehicle?.plate_number||"").trim().toUpperCase()',
            "passenger acceptance requires identifying vehicle details": "[vehicle.color,vehicle.make,vehicle.model,vehicle.vehicle_type].filter(Boolean).join(\" \")",
            "passenger acceptance displays an explicit confirmation": "window.confirm(",
            "passenger confirmation includes the exact Naira fare": '"\\nFare: "+fareLabel',
            "passenger confirmation includes the registration plate": '"\\nRegistration plate: "+confirmationPlate',
            "passenger acceptance still uses the guarded database RPC": 'db.rpc("customer_accept_driver_offer",{p_offer_id:offer.id})',
        }
        for label, marker in passenger_acceptance_checks.items():
            if marker not in html_source:
                raise SystemExit(f"FAIL: missing {label} in {html_path}")
            print(f"PASS: {label}")

        confirmation_start = html_source.find("const confirmationFare=Number(offer.offered_fare)")
        confirmation_dialog = html_source.find("const confirmOffer=window.confirm(", confirmation_start)
        assignment_rpc = html_source.find('db.rpc("customer_accept_driver_offer",{p_offer_id:offer.id})', confirmation_start)
        if confirmation_start < 0 or confirmation_dialog < confirmation_start or assignment_rpc < confirmation_dialog:
            raise SystemExit("FAIL: passenger driver assignment must occur only after fare and vehicle confirmation")
        print("PASS: passenger confirmation precedes driver assignment")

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
