# Paystack test acceptance — TIMOVO Area 3

Status: NOT RUN against Paystack. CI mocks and disposable SQL do not prove provider integration. Do not enable live payments or payouts to satisfy this checklist.

## Preconditions
- Isolated staging deployment and disposable passenger, driver, vehicle and accepted car booking.
- Paystack test keys configured only in staging secret storage; never paste secrets in logs, issues or chat.
- Confirm provider dashboard shows test mode, NGN, and staging callback/webhook endpoints. Record commit, environment, tester, timestamp and redacted booking ID.
- Confirm production and live approval flags remain untouched. Do not use real cards or personal data.

## Test cases
| ID | Action | Expected result |
|---|---|---|
| P01 | Start checkout once | One pending attempt linked to correct booking and passenger; NGN amount matches server fare. |
| P02 | Repeat checkout while pending | No second payable attempt or duplicate charge. |
| P03 | Complete Paystack sandbox success | Exact reference, amount, currency and metadata verified; one paid record. |
| P04 | Deliver identical signed webhook twice | One durable payment outcome; duplicate is harmless. |
| P05 | Invalid signature, reference, amount, currency or booking metadata | Rejected; booking remains unpaid. |
| P06 | Failed/abandoned sandbox payment | No paid state; retry follows documented rules. |
| P07 | Provider pending or unavailable | No false success or irreversible failure; retry/reconcile safely. |
| P08 | Unauthorized passenger requests status or refund | Denied; no sensitive provider data exposed. |
| P09 | Cancel eligible paid booking and request refund | One refund submission; original payment retained for audit. |
| P10 | Repeat refund request and webhook | No duplicate provider refund or double accounting. |
| P11 | Observe provider refund completion | Local state reconciles to confirmed refund, not merely submitted. |
| P12 | Refund failure or delayed observation | Remains unresolved/failed visibly; no false completion; support escalation. |
| P13 | Compare provider and local records | References, amounts, currency, state and timestamps reconcile without unexplained differences. |
| P14 | Attempt live key without explicit flags in isolated unit test only | Default denied; payments and payouts independently gated. Never test live operations against provider. |

## Evidence and sign-off
Record redacted provider reference, booking ID, request ID, expected/actual result, screenshots, and relevant redacted logs. Record whether webhook delivery was replayed manually or by provider. Do not mark PASS without actual test-mode evidence for P03, P04, P09, P11 and P13. Any duplicate charge/refund, unauthorized access, incorrect amount or false paid/refunded state is NO-GO. Independent operator review required before live activation; this checklist does not authorize it.
