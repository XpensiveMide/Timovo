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


if __name__ == "__main__":
    unittest.main()
