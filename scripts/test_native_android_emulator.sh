#!/usr/bin/env bash
set -euo pipefail

APK="${1:-android/app/build/outputs/apk/debug/app-debug.apk}"
PACKAGE="com.timovo.app"

test -f "$APK"
adb install -r "$APK"
adb logcat -c
adb shell monkey -p "$PACKAGE" 1
sleep 12

PID="$(adb shell pidof "$PACKAGE" | tr -d '\r')"
if [ -z "$PID" ]; then
  echo "TIMOVO Android process did not remain alive after launch."
  adb logcat -d -s AndroidRuntime:E
  exit 1
fi

if adb logcat -d -s AndroidRuntime:E | grep -q "FATAL EXCEPTION"; then
  echo "TIMOVO Android emulator launch produced a fatal Java exception."
  adb logcat -d -s AndroidRuntime:E
  exit 1
fi

echo "TIMOVO installed and remained running in Android emulator (PID $PID)."
