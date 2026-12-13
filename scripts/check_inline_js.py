#!/usr/bin/env python3
"""Syntax-check every inline JavaScript block in index.html with Node.js."""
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
        self._inline = False

    def handle_starttag(self, tag, attrs):
        attributes = dict(attrs)
        if attributes.get("id"):
            self.ids.append(attributes["id"])
        if tag.lower() != "script":
            return
        self._inline = "src" not in attributes
        self._current = [] if self._inline else None

    def handle_data(self, data):
        if self._current is not None:
            self._current.append(data)

    def handle_endtag(self, tag):
        if tag.lower() == "script" and self._current is not None:
            self.scripts.append("".join(self._current))
            self._current = None
            self._inline = False


def main():
    html_path = Path(sys.argv[1] if len(sys.argv) > 1 else "index.html")
    html_source = html_path.read_text(encoding="utf-8")
    for required in (
        'accept=".pdf,.jpg,.jpeg,.png,.heic,.heif,application/pdf,image/jpeg,image/png,image/heic,image/heif"',
        '"image/heic":"heic"',
        '"image/heif":"heif"',
    ):
        if required not in html_source:
            raise SystemExit("FAIL: missing mobile document-upload support: " + required)
    print("PASS: driver and vehicle document inputs support iPhone HEIC/HEIF")

    parser = InlineScriptParser()
    parser.feed(html_source)
    parser.close()

    # Protect the short-lived driver-discovery contract from accidental UI regressions.
    presence_checks = {
        "driver location watcher": "navigator.geolocation.watchPosition(timovoWriteDriverPresence",
        "stationary-driver heartbeat": "driverPresenceHeartbeatId=setInterval(refreshPresence,30000)",
        "immediate location refresh": "refreshPresence();",
        "heartbeat cleanup": "clearInterval(driverPresenceHeartbeatId)",
        "stop-sharing database cleanup": "from('driver_presence').delete()",
        "automatic page-exit watcher cleanup": "pagehide',timovoStopDriverPresenceWatch",
    }
    for label, marker in presence_checks.items():
        if marker not in html_source:
            raise SystemExit(f"FAIL: missing {label} in {html_path}")
        print(f"PASS: {label} is wired")

    duplicates = sorted({value for value in parser.ids if parser.ids.count(value) > 1})
    if duplicates:
        raise SystemExit("FAIL: duplicate HTML id(s): " + ", ".join(duplicates))
    print(f"PASS: {len(parser.ids)} unique static HTML id(s)")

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
        print(f"PASS: inline script {index} syntax is valid")

    print(f"PASS: checked {len(parser.scripts)} inline script(s) in {html_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
