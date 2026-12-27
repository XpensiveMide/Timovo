import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MODE = (ROOT / "supabase/functions/_shared/paystack-mode.ts").read_text(encoding="utf-8")
IDENTITY = (ROOT / "supabase/functions/_shared/paystack-transfer-identity.ts").read_text(encoding="utf-8")
HELPERS = (ROOT / "supabase/functions/admin-initiate-driver-payout/transfer_helpers.ts").read_text(encoding="utf-8")
INITIATE = (ROOT / "supabase/functions/admin-initiate-driver-payout/index.ts").read_text(encoding="utf-8")
CLAIM_MIGRATION = (
    ROOT / "supabase/migrations/20261223045500_driver_payout_transfer_initiation_claim.sql"
).read_text(encoding="utf-8")


class PaystackTransferSafetyTests(unittest.TestCase):
    def test_key_mode_parser_rejects_unknown_and_malformed_keys(self):
        self.assertIn(r"/^sk_test_[A-Za-z0-9]+$/", MODE)
        self.assertIn(r"/^sk_live_[A-Za-z0-9]+$/", MODE)
        self.assertIn("return null;", MODE)

    def test_live_transfer_requires_explicit_exact_true_flag(self):
        self.assertIn('mode === "test"', MODE)
        self.assertIn('mode === "live" && flag === "true"', MODE)
        self.assertIn("PAYSTACK_ALLOW_LIVE_PAYMENTS", INITIATE)
        self.assertIn("livePaystackMutationsAllowed(keyMode", INITIATE)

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



if __name__ == "__main__":
    unittest.main()
