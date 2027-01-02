#!/usr/bin/env bash
set -euo pipefail
: "${TRIP_SHARE_TEST_DATABASE_URL:?TRIP_SHARE_TEST_DATABASE_URL is required}"
tmp="$(mktemp -d)"
first_pid=""
cleanup() {
  if [[ -n "$first_pid" ]] && kill -0 "$first_pid" 2>/dev/null; then
    kill "$first_pid" 2>/dev/null || true
  fi
  rm -rf "$tmp"
}
trap cleanup EXIT

# Session A creates link number 20, then deliberately holds its transaction
# open. Session B requests a link for a different booking for the same user.
psql "$TRIP_SHARE_TEST_DATABASE_URL" -X -v ON_ERROR_STOP=1 >"$tmp/first.log" 2>&1 <<'SQL' &
BEGIN;
SET LOCAL request.jwt.claim.sub = '11111111-1111-4111-8111-111111111111';
SELECT public.create_my_trip_share(md5('timovo-trip-share-booking-20')::uuid, 60);
SELECT pg_sleep(5);
COMMIT;
SQL
first_pid=$!
sleep 1

if psql "$TRIP_SHARE_TEST_DATABASE_URL" -X -v ON_ERROR_STOP=1 >"$tmp/second.log" 2>&1 <<'SQL'
BEGIN;
SET LOCAL request.jwt.claim.sub = '11111111-1111-4111-8111-111111111111';
SELECT public.create_my_trip_share(md5('timovo-trip-share-booking-21')::uuid, 60);
COMMIT;
SQL
then
  echo "Second concurrent trip-share request unexpectedly exceeded the 20-link quota."
  exit 1
fi

if ! grep -qi "daily limit" "$tmp/second.log"; then
  cat "$tmp/second.log"
  echo "Second request failed for an unexpected reason; quota rejection was not proven."
  exit 1
fi

wait "$first_pid"
first_pid=""
if ! grep -q '"token"' "$tmp/first.log"; then
  cat "$tmp/first.log"
  echo "First trip-share request did not create the twentieth link."
  exit 1
fi

echo "Trip-share quota concurrency passed: one request created link 20; the competing request for another booking was rejected at 20."
