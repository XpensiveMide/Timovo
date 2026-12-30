import sys
import zipfile
from pathlib import Path

apk = Path(sys.argv[1] if len(sys.argv) > 1 else "android/app/build/outputs/apk/debug/app-debug.apk")
assert apk.is_file(), f"Android APK not found: {apk}"

with zipfile.ZipFile(apk) as archive:
    names = set(archive.namelist())
    assert "AndroidManifest.xml" in names
    assert "assets/capacitor.config.json" in names
    assert "assets/public/index.html" in names
    assert "assets/public/privacy.html" in names
    dex_names = sorted(name for name in names if name.endswith(".dex"))
    assert dex_names, "APK contains no compiled DEX files"

    config = archive.read("assets/capacitor.config.json").decode("utf-8")
    app = archive.read("assets/public/index.html").decode("utf-8")
    privacy = archive.read("assets/public/privacy.html").decode("utf-8")
    manifest = archive.read("AndroidManifest.xml")
    dex = b"".join(archive.read(name) for name in dex_names)

    assert '"appId": "com.timovo.app"' in config
    assert '"appName": "TIMOVO"' in config
    assert '"server.url"' not in config, "APK must use its bundled branch web runtime"
    assert 'window.Capacitor.registerPlugin("TimovoDriverLocation")' in app
    assert "Android driver live-location sharing" in privacy
    assert b"TimovoDriverLocationPlugin" in dex
    assert b"TimovoDriverLocationService" in dex

    manifest_strings = (
        b"TimovoDriverLocationService",
        b"android.permission.ACCESS_FINE_LOCATION",
        b"android.permission.ACCESS_COARSE_LOCATION",
        b"android.permission.FOREGROUND_SERVICE",
        b"android.permission.FOREGROUND_SERVICE_LOCATION",
        b"android.permission.POST_NOTIFICATIONS",
    )
    for value in manifest_strings:
        assert value in manifest or value.decode("ascii").encode("utf-16le") in manifest, (
            f"Android manifest is missing {value.decode('ascii')}"
        )

print(f"TIMOVO APK smoke checks passed: {apk} ({apk.stat().st_size} bytes)")
