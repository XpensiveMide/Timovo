import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MODE = (ROOT / "supabase/functions/_shared/paystack-mode.ts").read_text(encoding="utf-8")
IDENTITY = (ROOT / "supabase/functions/_shared/paystack-transfer-identity.ts").read_text(encoding="utf-8")
HELPERS = (ROOT / "supabase/functions/admin-initiate-driver-payout/transfer_helpers.ts").read_text(encoding="utf-8")
INITIATE = (ROOT / "supabase/functions/admin-initiate-driver-payout/index.ts").read_text(encoding="utf-8")
FINALIZE_V2 = (ROOT / "supabase/functions/admin-finalize-driver-payout-v2/index.ts").read_text(encoding="utf-8")
RECONCILE_PAYOUT = (ROOT / "supabase/functions/admin-reconcile-driver-payout/index.ts").read_text(encoding="utf-8")
PAYOUT_ACCOUNT = (ROOT / "supabase/functions/driver-payout-account/index.ts").read_text(encoding="utf-8")
CLAIM_MIGRATION = (
    ROOT / "supabase/migrations/20261223045500_driver_payout_transfer_initiation_claim.sql"
).read_text(encoding="utf-8")
FAIRFARE_READINESS = (
    ROOT / "supabase/migrations/20261227030000_require_https_fuel_sources_in_fairfare_readiness.sql"
).read_text(encoding="utf-8")
FAIRFARE_SUPPLY_READINESS = (
    ROOT / "supabase/migrations/20261227032000_add_supply_counts_to_fairfare_readiness.sql"
).read_text(encoding="utf-8")
OTP_CLAIM_MIGRATION = (
    ROOT / "supabase/migrations/20261227034000_claim_driver_payout_otp_finalization.sql"
).read_text(encoding="utf-8")
OTP_FINALIZATION_CLAIM = (
    ROOT / "supabase/migrations/20261227034000_claim_driver_payout_otp_finalization.sql"
).read_text(encoding="utf-8")


class PaystackTransferSafetyTests(unittest.TestCase):
    def test_fairfare_fuel_admin_form_requires_https_and_nonfuture_observation(self):
        self.assertIn("observedAt.getTime()>Date.now()", APP)
        self.assertIn('sourceUrlValid=parsedSourceUrl.protocol==="https:"', APP)
        self.assertIn('id="ffFuelSourceUrl" type="url" maxlength="500" required', APP)
        self.assertIn("source.length<2", APP)
        self.assertIn("url.length<=500", APP)
        self.assertIn("source_url:url", APP)
        self.assertIn("required HTTPS source link", APP)

    def test_fairfare_readiness_requires_https_fuel_sources_for_counts_and_market_gaps(self):
        self.assertEqual(FAIRFARE_READINESS.count("source_url ~* '^https://'"), 2)
        self.assertIn("into v_fresh_fuel_prices", FAIRFARE_READINESS)
        self.assertIn("into v_fuel_coverage_gaps", FAIRFARE_READINESS)
        self.assertEqual(FAIRFARE_READINESS.count("observed_at"), 4)
        self.assertEqual(FAIRFARE_READINESS.count("verified_at"), 4)
        self.assertEqual(FAIRFARE_READINESS.count("price_per_litre < 'Infinity'::numeric"), 1)
        self.assertEqual(FAIRFARE_READINESS.count("price_per_litre<'Infinity'::numeric"), 1)
        self.assertEqual(FAIRFARE_READINESS.count("source_name)) >= 2"), 1)
        self.assertEqual(FAIRFARE_READINESS.count("source_name))>=2"), 1)
        self.assertEqual(FAIRFARE_READINESS.count("observed_at <= now()"), 1)
        self.assertEqual(FAIRFARE_READINESS.count("observed_at<=now()"), 1)
        self.assertEqual(FAIRFARE_READINESS.count("verified_at <= now()"), 1)
        self.assertEqual(FAIRFARE_READINESS.count("verified_at<=now()"), 1)
        self.assertIn("now() - interval '72 hours'", FAIRFARE_READINESS)

    def test_fairfare_admin_readiness_reports_approved_vehicles_and_available_drivers(self):
        self.assertIn('"Available approved drivers",data.available_approved_drivers', APP)
        self.assertIn('"Approved vehicles",data.approved_vehicles', APP)
        self.assertIn("v_available_approved_drivers integer", FAIRFARE_SUPPLY_READINESS)
        self.assertIn("v_approved_vehicles integer", FAIRFARE_SUPPLY_READINESS)
        self.assertIn("d.is_available is true", FAIRFARE_SUPPLY_READINESS)
        self.assertIn("v.verification_status", FAIRFARE_SUPPLY_READINESS)
        self.assertIn("'available_approved_drivers', v_available_approved_drivers", FAIRFARE_SUPPLY_READINESS)
        self.assertIn("'approved_vehicles', v_approved_vehicles", FAIRFARE_SUPPLY_READINESS)
        self.assertIn("private.timovo_session_is_active()", FAIRFARE_SUPPLY_READINESS)
        self.assertIn("coalesce(auth.jwt()->>'aal','aal1') <> 'aal2'", FAIRFARE_SUPPLY_READINESS)

    def test_key_mode_parser_rejects_unknown_and_malformed_keys(self):
        self.assertIn(r"/^sk_test_[A-Za-z0-9]+$/", MODE)
        self.assertIn(r"/^sk_live_[A-Za-z0-9]+$/", MODE)
        self.assertIn("return null;", MODE)

    def test_driver_payout_recipient_setup_is_test_only_and_verifies_ownership(self):
        for required in (
            'getPaystackKeyMode(paystackKey)!=="test"',
            'timovo_validate_active_session',
            'driver.verification_status!=="approved"',
            'comparableName(String(profile.full_name))!==comparableName(accountName)',
            'body.confirmed!==true',
            'store_paystack_driver_recipient',
            'p_account_number_last4:account.slice(-4)',
        ):
            with self.subTest(required=required):
                self.assertIn(required, PAYOUT_ACCOUNT)
        self.assertNotIn('p_account_number:account', PAYOUT_ACCOUNT)

    def test_locked_payout_reconciliation_is_mfa_gated_test_only_and_verifies_before_recording(self):
        for required in (
            'if(keyMode!=="test")',
            'timovo_validate_active_session',
            'admin_list_driver_payout_transfers',
            'visible.status!=="initiating"',
            'transfer.status!=="initiating"',
            'matchesPaystackTransferIdentity(verified',
            'admin.rpc("record_paystack_driver_transfer_event"',
        ):
            with self.subTest(required=required):
                self.assertIn(required, RECONCILE_PAYOUT)
        self.assertNotIn('/transfer/finalize_transfer', RECONCILE_PAYOUT)
        verify=RECONCILE_PAYOUT.index('/transfer/verify/')
        record=RECONCILE_PAYOUT.index('admin.rpc("record_paystack_driver_transfer_event"')
        self.assertLess(verify,record)
        self.assertIn('status==="otp"', RECONCILE_PAYOUT)

    def test_admin_payout_queue_warns_on_locked_otp_transfers(self):
        self.assertIn('t.status==="initiating"', APP)
        self.assertIn("Verify Paystack status", APP)
        self.assertIn('db.functions.invoke("admin-reconcile-driver-payout"', APP)

    def test_admin_payout_queue_calls_the_hardened_otp_finalizer(self):
        self.assertIn('db.functions.invoke("admin-finalize-driver-payout-v2"', APP)
        self.assertNotIn('db.functions.invoke("admin-finalize-driver-payout"', APP)

    def test_otp_finalization_claim_is_atomic_service_role_only_and_single_use(self):
        self.assertIn("where reference=p_reference", OTP_FINALIZATION_CLAIM)
        self.assertIn("and status='otp'", OTP_FINALIZATION_CLAIM)
        self.assertIn("set status='initiating'", OTP_FINALIZATION_CLAIM)
        self.assertIn("updated_at=pg_catalog.now()", OTP_FINALIZATION_CLAIM)
        self.assertIn("return found;", OTP_FINALIZATION_CLAIM)
        self.assertIn("auth.role()", OTP_FINALIZATION_CLAIM)
        self.assertIn("'service_role'", OTP_FINALIZATION_CLAIM)
        self.assertIn("revoke all on function", OTP_FINALIZATION_CLAIM)
        self.assertIn("to service_role", OTP_FINALIZATION_CLAIM)
        claim = FINALIZE_V2.index('admin.rpc("claim_driver_payout_otp_finalization"')
        provider = FINALIZE_V2.index('https://api.paystack.co/transfer/finalize_transfer')
        self.assertLess(claim, provider)
        self.assertIn("remains locked for manual reconciliation", FINALIZE_V2)

    def test_v2_otp_finalization_uses_single_use_service_role_claim(self):
        self.assertIn('admin.rpc("claim_driver_payout_otp_finalization"', FINALIZE_V2)
        self.assertEqual(FINALIZE_V2.count('admin.rpc("claim_driver_payout_otp_finalization"'), 1)
        claim = FINALIZE_V2.index('admin.rpc("claim_driver_payout_otp_finalization"')
        finalize = FINALIZE_V2.index('const finalize=await fetch')
        self.assertLess(claim, finalize)
        self.assertIn("coalesce(auth.role(),'') <> 'service_role'", OTP_CLAIM_MIGRATION)
        self.assertIn("where reference=p_reference and status='otp'", OTP_CLAIM_MIGRATION)
        self.assertIn("set status='initiating'", OTP_CLAIM_MIGRATION)
        self.assertIn("grant execute on function public.claim_driver_payout_otp_finalization(text) to service_role", OTP_CLAIM_MIGRATION)

    def test_v2_otp_finalization_is_test_only_and_uses_mfa_admin_queue(self):
        self.assertIn('if(keyMode!=="test")', FINALIZE_V2)
        self.assertIn('timovo_validate_active_session', FINALIZE_V2)
        self.assertIn('admin_list_driver_payout_transfers', FINALIZE_V2)
        self.assertIn('row.status!=="otp"', FINALIZE_V2)
        self.assertIn('finalized.status!==true', FINALIZE_V2)
        self.assertNotIn('tx?.domain&&', FINALIZE_V2)

    def test_v2_otp_finalization_requires_exact_provider_identity_before_recording(self):
        for required in (
            "matchesPaystackTransferIdentity(verified",
            "reference:transfer.reference",
            "amountKobo",
            "recipientCode:recipient.recipient_code",
            "transferCode:transfer.provider_transfer_code",
            "keyMode",
            'recipient.status!=="active"',
            'recipient.currency!=="NGN"',
            '.eq("provider","paystack")',
            'transfer.status!=="otp"',
            'comp.decision_status!=="approved"',
            'booking.status!=="completed"',
            'payment.status!=="succeeded"',
            'Number(payment.amount_refunded)!==0',
            'Math.round(Number(payment.amount)*100)!==grossKobo',
        ):
            with self.subTest(required=required):
                self.assertIn(required, FINALIZE_V2)
        preflight = FINALIZE_V2.index('const {data:payment,error:paymentError}')
        finalize = FINALIZE_V2.index('const finalize=await fetch')
        verify = FINALIZE_V2.index("matchesPaystackTransferIdentity(verified")
        record = FINALIZE_V2.index('admin.rpc("record_paystack_driver_transfer_event"', verify)
        self.assertLess(preflight, finalize)
        self.assertLess(verify, record)
        self.assertIn('["pending","otp","success","failed","reversed"]', FINALIZE_V2)

    def test_live_transfer_is_blocked_until_protected_otp_finalization_is_replaced(self):
        self.assertIn('mode === "test"', MODE)
        self.assertIn('mode === "live" && flag === "true"', MODE)
        self.assertIn('if(keyMode!=="test")', INITIATE)
        self.assertIn("restricted to Paystack test mode", INITIATE)
        self.assertNotIn("livePaystackMutationsAllowed", INITIATE)

    def test_provider_domain_must_match_key_mode_exactly(self):
        self.assertIn("return domain === mode;", MODE)
        self.assertIn("paystackDomainMatches(tx.domain, expected.keyMode)", IDENTITY)
        self.assertNotIn("tx.domain &&", IDENTITY)
        self.assertNotIn("tx.domain !==", IDENTITY)

    def test_transfer_identity_requires_all_financial_identifiers(self):
        for required in (
            "tx.reference === expected.reference",
            "tx.amount === expected.amountKobo",
            'tx.currency === "NGN"',
            "recipient?.recipient_code === expected.recipientCode",
            "tx.transfer_code === expected.transferCode",
        ):
            with self.subTest(required=required):
                self.assertIn(required, IDENTITY)
        self.assertIn("Number.isSafeInteger(tx.amount)", IDENTITY)
        self.assertIn("Number.isSafeInteger(expected.amountKobo)", IDENTITY)

    def test_initiation_verifies_provider_response_before_recording_status(self):
        self.assertIn("validatePaystackTransferVerification(provider,verified", INITIATE)
        verify = INITIATE.index("validatePaystackTransferVerification(provider,verified")
        record = INITIATE.index('admin.rpc("record_paystack_driver_transfer_event"', verify)
        self.assertLess(verify, record)
        self.assertIn("The same reference is locked", INITIATE)

    def test_database_claim_is_single_use_and_mfa_protected(self):
        self.assertIn("private.timovo_session_is_active()", CLAIM_MIGRATION)
        self.assertIn("exists(select 1 from public.admin_users", CLAIM_MIGRATION)
        self.assertIn("auth.jwt()->>'aal','aal1')<>'aal2'", CLAIM_MIGRATION)
        self.assertIn("where id=p_transfer_id and status='prepared' returning * into v", CLAIM_MIGRATION)
        self.assertIn("do not create a second transfer", CLAIM_MIGRATION)
        self.assertIn("revoke all on function public.admin_claim_driver_payout_transfer(uuid) from public,anon", CLAIM_MIGRATION)
        self.assertIn("grant execute on function public.admin_claim_driver_payout_transfer(uuid) to authenticated", CLAIM_MIGRATION)


APP = (ROOT / "index.html").read_text(encoding="utf-8")
CAR_QUOTE = (ROOT / "supabase/functions/fairfare-quote/index.ts").read_text(encoding="utf-8")
MOTO_QUOTE = (ROOT / "supabase/functions/fairfare-motorcycle-quote/index.ts").read_text(encoding="utf-8")
OFFER_MIGRATION = "\\n".join(
    p.read_text(encoding="utf-8")
    for p in sorted((ROOT / "supabase/migrations").glob("*.sql"))
    if "driver_submit_fare_offer_with_quote" in p.read_text(encoding="utf-8")
)


class FairFareDriverProtectionTests(unittest.TestCase):
    def test_driver_offer_requires_a_fresh_server_issued_quote(self):
        self.assertIn('quoteFunction=job.service_type==="express"', APP)
        self.assertIn('quote.status!=="quote_ready" || !quote.quoteId', APP)
        self.assertIn('p_quote_id: quote.quoteId', APP)
        self.assertIn("driver_submit_fare_offer_with_quote", APP)

    def test_driver_sees_fee_net_and_minimum_before_confirming(self):
        for required in (
            "actualPlatformFee",
            "actualDriverNet",
            "requiredDriverNet",
            "minimumPassengerFare",
            "Your estimated driver net",
            "TIMOVO fee on your fare",
            "Protected minimum fare",
            "window.confirm(fareReview)",
        ):
            with self.subTest(required=required):
                self.assertIn(required, APP)
        self.assertIn("actualDriverNet+0.001<requiredDriverNet", APP)

    def test_server_offer_rpc_locks_booking_and_consumes_quote_once(self):
        self.assertTrue(OFFER_MIGRATION, "Offer RPC migration source must exist in the branch.")
        for required in (
            "private.timovo_session_is_active()",
            "for update",
            "v_quote.consumed_at is not null",
            "v_quote.expires_at <= pg_catalog.now()",
            "p_offered_fare < v_quote.minimum_passenger_fare",
            "v_driver.verification_status <> 'approved'",
            "v_driver.is_available is distinct from true",
            "v.verification_status = 'approved'",
            "update private.fairfare_quotes set consumed_at",
            "consumed_offer_id = v_offer_id",
        ):
            with self.subTest(required=required):
                self.assertIn(required, OFFER_MIGRATION)

    def test_car_quotes_fail_closed_without_routing_approvals_and_fresh_inputs(self):
        for required in (
            "coordinateApproval",
            "licenseApproval",
            "noticeApproval",
            "ORS_API_KEY",
            "fairfare_consume_route_quota",
            "verified_at",
            "observed_at",
            "72 * 60 * 60 * 1000",
            "expiresAt",
            "fairfare_store_quote",
        ):
            with self.subTest(required=required):
                self.assertIn(required, CAR_QUOTE)

    def test_motorcycle_quotes_have_separate_provider_and_parcel_cost_protection(self):
        for required in (
            "GOOGLE_MAPS_ROUTES_API_KEY",
            "TWO_WHEELER",
            "fairfare_consume_route_quota",
            "parcel_handling_minutes",
            "parcel_cost_per_kg",
            "parcel_cost_per_litre_volume",
            "fragile_parcel_surcharge",
            "required_driver_net",
            "google-routes-two-wheeler",
            "fairfare_store_quote",
            "expiresAt",
        ):
            with self.subTest(required=required):
                self.assertIn(required, MOTO_QUOTE)


    def test_uncertain_provider_outcomes_stay_locked_for_manual_reconciliation(self):
        self.assertIn('status:"initiating"', INITIATE)
        self.assertIn("This reference is locked against duplicate initiation", INITIATE)
        self.assertIn("The reference is locked; reconcile it in Paystack before retrying", INITIATE)
        self.assertIn("The same reference is locked; check Paystack before any retry", INITIATE)
        self.assertIn("manual reconciliation", INITIATE)
        self.assertNotIn("retryTransfer", INITIATE)

    def test_only_allowlisted_verified_provider_states_are_recorded(self):
        self.assertIn('["pending","otp","success","failed","reversed"]', INITIATE)
        self.assertIn('p_status:providerStatus', INITIATE)
        self.assertIn('["success","failed","reversed"].includes(providerStatus)', INITIATE)
        self.assertIn('providerStatus==="success"?"Paystack verified the transfer as successful."', INITIATE)
        self.assertIn('no paid status was recorded', INITIATE)

    def test_database_payment_and_recipient_snapshots_are_rechecked_before_claim(self):
        for required in (
            'recipient.status!=="active"',
            'recipient.currency!=="NGN"',
            'payment.status!=="succeeded"',
            'Number(payment.amount_refunded)!==0',
            'booking.status!=="completed"',
            'booking.driver_id!==transfer.driver_id',
            'Number(payment.amount)!==Number(transfer.gross_fare)',
            'transfer.status!=="prepared"',
        ):
            with self.subTest(required=required):
                self.assertIn(required, INITIATE)
        claim = INITIATE.index('user.rpc("admin_claim_driver_payout_transfer"')
        provider_call = INITIATE.index('fetch("https://api.paystack.co/transfer"')
        self.assertLess(claim, provider_call)




PAYOUT_LEDGER = (ROOT / "supabase/migrations/20261223034500_verified_driver_payout_ledger.sql").read_text(encoding="utf-8")
COMPENSATION_LEDGER = (ROOT / "supabase/migrations/20261223040000_driver_cancellation_compensation_ledger.sql").read_text(encoding="utf-8")
PAYOUT_RECONCILIATION = (ROOT / "supabase/migrations/20261223062000_reconcile_trip_earnings_payouts.sql").read_text(encoding="utf-8")


class DriverEarningsLedgerTests(unittest.TestCase):
    def test_driver_ledger_separates_gross_fee_and_generated_net(self):
        self.assertIn("gross_fare numeric(14,2)", PAYOUT_LEDGER)
        self.assertIn("platform_fee numeric(14,2)", PAYOUT_LEDGER)
        self.assertIn("driver_net numeric(14,2) generated always as (gross_fare-platform_fee)", PAYOUT_LEDGER)
        self.assertIn("unique (booking_id)", PAYOUT_LEDGER)
        self.assertIn("provider_status='success'", PAYOUT_LEDGER)

    def test_only_verified_successful_settlement_can_create_earnings_record(self):
        self.assertIn("coalesce(auth.role(),'') <> 'service_role'", PAYOUT_LEDGER)
        self.assertIn("p_provider_status <> 'success'", PAYOUT_LEDGER)
        self.assertIn("b.status='completed'", PAYOUT_LEDGER)
        self.assertIn("b.driver_id=p_driver_id", PAYOUT_LEDGER)
        self.assertIn("b.agreed_fare=p_gross_fare", PAYOUT_LEDGER)
        self.assertIn("grant select on public.driver_payout_ledger to authenticated", PAYOUT_LEDGER)
        self.assertIn("using (driver_id=auth.uid())", PAYOUT_LEDGER)

    def test_trip_payout_requires_completed_trip_and_fully_paid_non_refunded_payment(self):
        for required in (
            "v_transfer.fare_quote_id is null",
            "v_transfer.amount_kobo<>round(v_transfer.driver_net*100)::bigint",
            "v_booking.status<>'completed'",
            "v_booking.driver_id<>v_transfer.driver_id",
            "v_payment.status<>'succeeded'",
            "v_payment.amount_refunded<>0",
            "v_payment.paid_at is null",
            "record_verified_driver_cancellation_compensation",
            "insert into public.driver_payout_ledger",
        ):
            with self.subTest(required=required):
                self.assertIn(required, PAYOUT_RECONCILIATION)

    def test_reversals_are_audited_and_compensation_returns_to_unpaid_approved_state(self):
        self.assertIn("create table if not exists public.driver_payout_reversals", PAYOUT_RECONCILIATION)
        self.assertIn("set provider_status='reversed'", PAYOUT_RECONCILIATION)
        self.assertIn("insert into public.driver_payout_reversals", PAYOUT_RECONCILIATION)
        self.assertIn("set decision_status='approved',provider=null,provider_reference=null", PAYOUT_RECONCILIATION)
        self.assertIn("decision_status='paid'", PAYOUT_RECONCILIATION)
        self.assertIn("Only verified payment webhook may record compensation", COMPENSATION_LEDGER)
        self.assertIn("decision_status='approved' and provider_reference is null", COMPENSATION_LEDGER)



PAYOUT_PREPARATION = (ROOT / "supabase/migrations/20261223061000_secure_trip_earnings_payout_preparation.sql").read_text(encoding="utf-8")
PAYOUT_CANDIDATES = (ROOT / "supabase/migrations/20261223064000_admin_trip_earnings_payout_candidates.sql").read_text(encoding="utf-8")


class DriverPayoutPreparationTests(unittest.TestCase):
    def test_preparation_is_admin_mfa_gated_and_never_initiates_provider_transfer(self):
        self.assertIn("private.timovo_session_is_active()", PAYOUT_PREPARATION)
        self.assertIn("exists(select 1 from public.admin_users", PAYOUT_PREPARATION)
        self.assertIn("auth.jwt()->>'aal','aal1')<>'aal2'", PAYOUT_PREPARATION)
        self.assertIn("admin_prepare_trip_earnings_payout", PAYOUT_PREPARATION)
        self.assertNotIn("api.paystack.co/transfer", PAYOUT_PREPARATION)
        self.assertIn("'NGN','prepared','paystack'", PAYOUT_PREPARATION)

    def test_preparation_requires_unique_completed_trip_payment_and_fare_quote(self):
        for required in (
            "v_booking.status<>'completed'",
            "v_booking.currency<>'NGN'",
            "A trip-earnings payout has already been prepared",
            "A payout ledger entry already exists",
            "o.status='accepted'",
            "q.consumed_offer_id=v_offer.id",
            "v_success_count<>1",
            "v_payment.amount_refunded<>0",
            "v_payment.amount<>v_booking.agreed_fare",
            "r.status='active'",
            "v_net<v_quote.required_driver_net",
        ):
            with self.subTest(required=required):
                self.assertIn(required, PAYOUT_PREPARATION)

    def test_prepared_transfer_has_immutable_amount_snapshot_and_unique_booking(self):
        for required in (
            "gross_fare = platform_fee + driver_net",
            "amount_kobo = round(driver_net * 100)::bigint",
            "driver_payout_transfers_trip_earnings_booking_uidx",
            "driver_payout_transfers_payment_attempt_uidx",
            "driver_payout_transfers_fare_quote_uidx",
        ):
            with self.subTest(required=required):
                self.assertIn(required, PAYOUT_PREPARATION)

    def test_admin_candidates_require_completed_paid_trip_and_active_recipient(self):
        self.assertIn("auth.jwt()->>'aal','aal1')<>'aal2'", PAYOUT_CANDIDATES)
        self.assertIn("b.status='completed'", PAYOUT_CANDIDATES)
        self.assertIn("p.status='succeeded'", PAYOUT_CANDIDATES)
        self.assertIn("p.amount_refunded=0", PAYOUT_CANDIDATES)
        self.assertIn("q.consumed_at is not null", PAYOUT_CANDIDATES)
        self.assertIn("r.status='active'", PAYOUT_CANDIDATES)
        self.assertIn("not exists(select 1 from public.driver_payout_transfers", PAYOUT_CANDIDATES)



EARNINGS_STATEMENT = (ROOT / "supabase/migrations/20261223091000_driver_earnings_statement_read_model.sql").read_text(encoding="utf-8")


class DriverEarningsStatementTests(unittest.TestCase):
    def test_statement_is_session_bound_to_the_signed_in_driver(self):
        self.assertIn("private.timovo_session_is_active()", EARNINGS_STATEMENT)
        self.assertIn("v_driver uuid:=auth.uid()", EARNINGS_STATEMENT)
        self.assertIn("not exists(select 1 from public.drivers d where d.id=v_driver)", EARNINGS_STATEMENT)
        self.assertIn("exists(select 1 from public.admin_users a where a.user_id=v_driver)", EARNINGS_STATEMENT)
        self.assertIn("grant execute on function public.driver_get_my_earnings_statement(integer) to authenticated", EARNINGS_STATEMENT)

    def test_statement_restricts_history_window_and_never_exposes_other_driver_rows(self):
        self.assertIn("p_limit<1 or p_limit>100", EARNINGS_STATEMENT)
        self.assertIn("where driver_id=v_driver", EARNINGS_STATEMENT)
        self.assertIn("where driver_id=v_driver and purpose='trip_earnings'", EARNINGS_STATEMENT)
        for sensitive_field in ("provider_reference", "account_number", "recipient_code", "email", "phone"):
            with self.subTest(field=sensitive_field):
                self.assertNotIn("'" + sensitive_field + "'", EARNINGS_STATEMENT)

    def test_only_verified_successes_count_as_paid_and_reversals_are_separate(self):
        self.assertIn("sum(driver_net) filter(where provider_status='success')", EARNINGS_STATEMENT)
        self.assertIn("sum(driver_net) filter(where provider_status='reversed')", EARNINGS_STATEMENT)
        self.assertIn("'verified_net_paid'", EARNINGS_STATEMENT)
        self.assertIn("'reversed_net'", EARNINGS_STATEMENT)
        self.assertIn("where driver_id=v_driver", EARNINGS_STATEMENT)

    def test_pending_and_failed_transfers_are_activity_not_paid_earnings(self):
        self.assertIn("'transfer_activity'", EARNINGS_STATEMENT)
        self.assertIn("where driver_id=v_driver and purpose='trip_earnings'", EARNINGS_STATEMENT)
        self.assertIn("'failure_reason',case when t.status in ('failed','rejected')", EARNINGS_STATEMENT)
        self.assertNotIn("sum(amount_kobo)", EARNINGS_STATEMENT)


CAR_FAIRFARE = (ROOT / "supabase/functions/fairfare-quote/index.ts").read_text(encoding="utf-8")
MOTORCYCLE_FAIRFARE = (ROOT / "supabase/functions/fairfare-motorcycle-quote/index.ts").read_text(encoding="utf-8")


class FairFareProviderAndEligibilityTests(unittest.TestCase):
    def test_car_route_provider_fails_closed_until_all_privacy_and_license_approvals(self):
        for required in (
            'Deno.env.get("ORS_USER_COORDINATES_APPROVED") === "true"',
            'Deno.env.get("ORS_LICENSE_APPROVED") === "true"',
            'Deno.env.get("ORS_PRIVACY_NOTICE_PUBLISHED") === "true"',
            "Live route pricing is disabled until all provider approvals are complete.",
            "provider_approval_required",
        ):
            with self.subTest(required=required):
                self.assertIn(required, CAR_FAIRFARE)
        self.assertLess(CAR_FAIRFARE.index("provider_approval_required"), CAR_FAIRFARE.index("fetch(API_URL"))

    def test_motorcycle_route_provider_fails_closed_until_privacy_billing_and_notice_approvals(self):
        for required in (
            'Deno.env.get("GOOGLE_ROUTES_COORDINATES_APPROVED")==="true"',
            'Deno.env.get("GOOGLE_ROUTES_BILLING_APPROVED")==="true"',
            'Deno.env.get("GOOGLE_ROUTES_NOTICE_PUBLISHED")==="true"',
            "Motorcycle routing remains disabled until coordinate privacy, billing/terms and privacy-notice approvals are completed.",
            "provider_approval_required",
        ):
            with self.subTest(required=required):
                self.assertIn(required, MOTORCYCLE_FAIRFARE)
        self.assertLess(MOTORCYCLE_FAIRFARE.index("provider_approval_required"), MOTORCYCLE_FAIRFARE.index("fetch(ROUTES_URL"))

    def test_car_quotes_reject_wrong_service_type_and_unapproved_driver_vehicle_documents(self):
        for required in (
            'booking.service_type !== "ride"',
            'driver.verification_status !== "approved"',
            "driver.is_available !== true",
            'vehicle.verification_status !== "approved"',
            "vehicle_has_current_documents",
            "driver_has_current_license",
            "This city is not currently enabled for service",
            "Date.now() - Date.parse(presence.updated_at) > 90000",
        ):
            with self.subTest(required=required):
                self.assertIn(required, CAR_FAIRFARE)

    def test_motorcycle_quotes_require_local_express_parcel_and_reject_unsafe_dimensions(self):
        for required in (
            'booking.service_type!=="express"',
            'booking.journey_type!=="local"',
            'parcel.restricted_items_acknowledged!==true',
            "Number(parcel.weight_kg)>20",
            "Number(v)>60",
            'vehicle.vehicle_type!=="motorcycle"',
            "vehicle_has_current_documents",
            "driver_has_current_license",
            "Date.now()-Date.parse(presence.updated_at)>90000",
        ):
            with self.subTest(required=required):
                self.assertIn(required, MOTORCYCLE_FAIRFARE)

    def test_both_quote_paths_reject_nonfinite_fuel_prices_and_missing_non_https_sources(self):
        for source in (CAR_FAIRFARE, MOTORCYCLE_FAIRFARE):
            with self.subTest(source="car" if source is CAR_FAIRFARE else "motorcycle"):
                self.assertIn("Number.isFinite(Number(fuel.price_per_litre))", source)
                self.assertIn("typeof fuel.source_url !== \"string\"", source) if source is CAR_FAIRFARE else self.assertIn('typeof fuel.source_url!=="string"', source)
                self.assertIn("https:", source)

    def test_both_quote_paths_require_complete_cost_profiles_and_fresh_verified_fuel(self):
        for source in (CAR_FAIRFARE, MOTORCYCLE_FAIRFARE):
            with self.subTest(source="car" if source is CAR_FAIRFARE else "motorcycle"):
                self.assertIn("vehicle_cost_profiles", source)
                self.assertIn("litres_per_100km", source)
                self.assertIn("target_driver_earnings", source)
                self.assertIn("fairfare_fuel_prices", source)
                self.assertIn("verified_at", source)
                freshness_window = "72 * 60 * 60 * 1000" if source is CAR_FAIRFARE else "72*60*60*1000"
                self.assertIn(freshness_window, source)

if __name__ == "__main__":
    unittest.main()
