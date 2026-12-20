#!/usr/bin/env bash
set -euo pipefail

DB_URL="${LOCAL_DB_URL:-postgresql://postgres:postgres@localhost:5432/timovo_test}"
ADMIN="aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
PAYMENT="bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb"
REQUEST="cccccccc-cccc-4ccc-8ccc-cccccccccccc"
OUT_A="$(mktemp)"
OUT_B="$(mktemp)"
trap 'rm -f "$OUT_A" "$OUT_B"' EXIT

psql "$DB_URL" -X -q -v ON_ERROR_STOP=1 <<SQL
INSERT INTO public.admin_users(user_id) VALUES ('$ADMIN') ON CONFLICT DO NOTHING;
INSERT INTO public.trip_payment_attempts (
  id, booking_id, payer_id, provider, provider_reference, idempotency_key,
  amount, currency, status, amount_refunded, paid_at
) VALUES (
  '$PAYMENT', gen_random_uuid(), '$ADMIN', 'paystack', 'concurrent_claim_payment',
  'concurrent_claim_idem', 1000.00, 'NGN', 'succeeded', 0, now()
) ON CONFLICT (id) DO NOTHING;
INSERT INTO public.trip_refund_requests (
  id, payment_attempt_id, booking_id, passenger_id, amount,
  currency, passenger_reason, status
) VALUES (
  '$REQUEST', '$PAYMENT', gen_random_uuid(), '$ADMIN', 250.00,
  'NGN', 'Concurrent claim fixture', 'approved'
) ON CONFLICT (id) DO NOTHING;
SQL

# Hold the first transaction open after its claim so the second independent
# PostgreSQL session must wait on the same refund row lock.
(
  psql "$DB_URL" -X -qAt -v ON_ERROR_STOP=1 >"$OUT_A" <<SQL
BEGIN;
SET request.jwt.claim.sub = '$ADMIN';
SET request.jwt.claim.aal = 'aal2';
SELECT public.admin_claim_trip_refund_submission('$REQUEST')::text;
DO \$\$ BEGIN PERFORM pg_sleep(2); END \$\$;
COMMIT;
SQL
) &
PID_A=$!
sleep 0.3
psql "$DB_URL" -X -qAt -v ON_ERROR_STOP=1 >"$OUT_B" <<SQL
BEGIN;
SET request.jwt.claim.sub = '$ADMIN';
SET request.jwt.claim.aal = 'aal2';
SELECT public.admin_claim_trip_refund_submission('$REQUEST')::text;
COMMIT;
SQL
wait "$PID_A"

python3 - "$OUT_A" "$OUT_B" <<'PY'
import json, sys
a = json.loads(open(sys.argv[1]).read().strip())
b = json.loads(open(sys.argv[2]).read().strip())
results = [a, b]
allowed = [item for item in results if item.get("submission_allowed") is True]
recovery = [item for item in results if item.get("submission_allowed") is False and item.get("reconciliation_only") is True]
if len(allowed) != 1 or len(recovery) != 1:
    raise SystemExit(f"Expected exactly one POST-authorized claim and one recovery-only claim: {results}")
if allowed[0].get("refund_reference") != recovery[0].get("refund_reference"):
    raise SystemExit(f"Concurrent claims returned different stable references: {results}")
print("PASS: two concurrent database sessions produced exactly one submission authorization")
PY
