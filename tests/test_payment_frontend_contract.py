import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class PaymentFrontendContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.index = (ROOT / "index.html").read_text(encoding="utf-8")
        start = cls.index.index("async function startTripPayment")
        end = cls.index.index("async function loadBookings", start)
        cls.checkout = cls.index[start:end]
        history_end = cls.index.index("db.auth.onAuthStateChange", end)
        cls.history = cls.index[end:history_end]

    def test_checkout_is_created_only_by_authenticated_edge_function(self):
        self.assertIn('if(!currentUser)', self.checkout)
        self.assertIn('db.functions.invoke("trip-payment-checkout"', self.checkout)
        self.assertIn("booking_id:bookingId", self.checkout)
        self.assertIn("idempotency_key:crypto.randomUUID()", self.checkout)

    def test_browser_redirect_requires_server_returned_checkout_url(self):
        self.assertIn("if(!data?.authorization_url)", self.checkout)
        self.assertIn("window.location.assign(data.authorization_url)", self.checkout)
        self.assertNotIn("window.location.assign(bookingId)", self.checkout)

    def test_checkout_frontend_does_not_write_payment_success(self):
        self.assertNotIn('from("trip_payment_attempts").insert', self.checkout)
        self.assertNotIn('from("trip_payment_attempts").update', self.checkout)
        self.assertNotIn('status:"succeeded"', self.checkout)

    def test_payment_history_is_read_from_server_payment_attempts(self):
        self.assertIn('from("trip_payment_attempts")', self.history)
        self.assertIn('payment?.status==="succeeded"', self.history)
        self.assertIn('payment?.status==="pending"', self.history)

    def test_payment_button_requires_accepted_booking_and_unpaid_state(self):
        self.assertIn('if(item.status==="accepted" && payment?.status!=="succeeded")', self.history)
        self.assertIn('startTripPayment(item.id,payButton)', self.history)

    def test_driver_fare_acceptance_uses_authorized_rpc(self):
        self.assertIn('db.rpc("customer_accept_driver_offer"', self.history)
        self.assertNotIn('from("bookings").update({driver_id', self.history)


if __name__ == "__main__":
    unittest.main()
