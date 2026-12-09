import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class PwaShellTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.index = (ROOT / "index.html").read_text(encoding="utf-8")
        cls.worker = (ROOT / "sw.js").read_text(encoding="utf-8")
        cls.manifest = json.loads((ROOT / "manifests.webmanifest").read_text(encoding="utf-8"))

    def test_manifest_is_valid_and_scoped_to_app(self):
        self.assertEqual(self.manifest["start_url"], "./")
        self.assertEqual(self.manifest["scope"], "./")
        self.assertEqual(self.manifest["display"], "standalone")
        for icon in self.manifest["icons"]:
            self.assertTrue((ROOT / icon["src"].removeprefix("./")).is_file())

    def test_index_links_manifest_icon_and_registers_worker_securely(self):
        self.assertIn('href="manifests.webmanifest"', self.index)
        self.assertIn('href="timovo-icon.svg"', self.index)
        self.assertIn('"serviceWorker" in navigator && window.isSecureContext', self.index)
        self.assertIn('navigator.serviceWorker.register("./sw.js")', self.index)

    def test_worker_shell_assets_exist(self):
        match = re.search(r"const APP_SHELL = \[(.*?)\];", self.worker, re.S)
        self.assertIsNotNone(match, "APP_SHELL list must exist")
        assets = re.findall(r'"([^"]+)"', match.group(1))
        self.assertTrue(assets, "APP_SHELL must not be empty")
        for asset in assets:
            path = ROOT / asset.removeprefix("./")
            if asset in ("", "./"):
                self.assertTrue(path.is_dir(), asset)
            else:
                self.assertTrue(path.is_file(), asset)

    def test_asset_extension_pattern_matches_file_extensions(self):
        # One escaped dot is required; two backslashes break normal extension matching.
        self.assertIn(
            r"const isAppAsset = /\.(?:css|js|svg|png|jpg|jpeg|webp|woff2?)$/i",
            self.worker,
        )

    def test_worker_excludes_non_get_and_cross_origin_requests(self):
        self.assertIn('if (request.method !== "GET") return;', self.worker)
        self.assertIn("if (url.origin !== self.location.origin) return;", self.worker)

    def test_offline_fallback_does_not_claim_transactions_were_submitted(self):
        self.assertIn("No booking, payment, or trip has been submitted.", self.worker)

    def test_cache_version_is_bumped_after_worker_fix(self):
        self.assertIn('const CACHE_NAME = CACHE_PREFIX + "v3";', self.worker)

    def test_booking_form_has_guidance_for_all_five_services(self):
        for service in ("ride", "express", "logistics", "executive", "business"):
            self.assertIn(service + ":", self.index)
        self.assertIn('id="bookingGuidance"', self.index)

    def test_booking_rejects_invalid_or_identical_locations(self):
        self.assertIn("pickup.length<3||destination.length<3", self.index)
        self.assertIn("pickup.toLocaleLowerCase()===destination.toLocaleLowerCase()", self.index)
        self.assertIn("nationalLocations.some(item=>item.state===state&&item.city===city)", self.index)

    def test_booking_validates_phone_without_assuming_only_one_country_format(self):
        self.assertIn(r"/^\\+?[0-9]{7,15}$/", self.index)
        self.assertIn("You may include your country code.", self.index)

    def test_booking_submission_prevents_double_submit_and_restores_button(self):
        self.assertIn("let bookingSubmissionInProgress=false;", self.index)
        self.assertIn("if(bookingSubmissionInProgress)return;", self.index)
        self.assertIn("submitButton.disabled=true;", self.index)
        self.assertIn("submitButton.disabled=false;", self.index)

    def test_existing_driver_sets_fare_and_booking_schema_contract_is_preserved(self):
        self.assertIn("customer_offer:null", self.index)
        self.assertIn('vehicle_type:document.getElementById("vehicle").value', self.index)
        self.assertIn('db.from("bookings").insert(booking)', self.index)
        self.assertNotIn("parcel_weight:", self.index)
        self.assertNotIn("passenger_count:", self.index)


if __name__ == "__main__":
    unittest.main()
