#!/usr/bin/env bash
set -euo pipefail

PGURL="${PGURL:-postgresql://postgres:postgres@localhost:5432/timovo_test}"
REQUEST_ID="00000000-0000-0000-0000-000000000004"
ADMIN_ID="00000000-0000-0000-0000-000000000099"

# A fresh synthetic approved refund is used so this test is independent of the
# preceding single-session recovery fixture.
psql "$PGURL" --set ON_ERROR_STOP=1 --quiet <<SQL
INSERT INTO public.trip_payment_attempts(
  id,booking_id,payer_id,provider,provider_reference,idempotency_key,amount,currency,status
) VALUES (
 '00000000-0000-0000-0000-000000000094',
 '00000000-0000-0000-0000-000000000084',
 '$ADMIN_ID','paystack','TIMOVO_TEST_CHARGE_94','test-refund-94',1000,'NGN','succeeded'
);
INSERT INTO public.trip_refund_requests(
  id,payment_attempt_id,amount,passenger_reason,status,provider_refund_id
) VALUES (
 '$REQUEST_ID','00000000-0000-0000-0000-000000000094',250,
 'synthetic concurrent claim','approved',NULL
);
SQL

# Session A holds the request row lock briefly, then claims it. Session B starts
# while A owns the lock and must observe the committed processing state.
psql "$PGURL" --set ON_ERROR_STOP=1 --quiet --tuples-only --no-align > /tmp/timovo-refund-claim-a.out <<SQL &
BEGIN;
SELECT id FROM public.trip_refund_requests WHERE id='$REQUEST_ID' FOR UPDATE;
SELECT pg_sleep(2);
SET ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','$ADMIN_ID',false);
SELECT set_config('request.jwt.claims','{"aal":"aal2","sub":"$ADMIN_ID"}',false);
SELECT set_config('request.jwt.claim.session_active','true',false);
SELECT public.admin_claim_trip_refund_submission('$REQUEST_ID');
COMMIT;
SQL
PID_A=$!

sleep 0.25
psql "$PGURL" --set ON_ERROR_STOP=1 --quiet --tuples-only --no-align > /tmp/timovo-refund-claim-b.out <<SQL
SET ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','$ADMIN_ID',false);
SELECT set_config('request.jwt.claims','{"aal":"aal2","sub":"$ADMIN_ID"}',false);
SELECT set_config('request.jwt.claim.session_active','true',false);
SELECT public.admin_claim_trip_refund_submission('$REQUEST_ID');
SQL

wait "$PID_A"

if ! grep -q '"action": "submit"' /tmp/timovo-refund-claim-a.out; then
  echo "FAIL: first concurrent claimant did not receive submit action"
  cat /tmp/timovo-refund-claim-a.out
  exit 1
fi
if ! grep -q '"action": "reconcile"' /tmp/timovo-refund-claim-b.out; then
  echo "FAIL: second concurrent claimant did not receive reconcile-only action"
  cat /tmp/timovo-refund-claim-b.out
  exit 1
fi

echo "PASS: two independent PostgreSQL sessions contend on one refund; exactly one receives submit and the other receives reconcile"
