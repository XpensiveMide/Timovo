import pathlib
import unittest

MIGRATION = pathlib.Path("supabase/migrations/20261221000200_passenger_saved_places.sql").read_text()

class PassengerSavedPlacesMigrationTests(unittest.TestCase):
    def test_saved_places_are_owner_scoped(self):
        self.assertIn("create table if not exists public.passenger_saved_places", MIGRATION)
        self.assertIn("alter table public.passenger_saved_places enable row level security", MIGRATION)
        for action in ("select", "insert", "update", "delete"):
            self.assertIn(f"passenger_saved_places_{action}_own", MIGRATION)

    def test_clients_only_receive_authenticated_crud(self):
        self.assertIn("to authenticated using (user_id = (select auth.uid()))", MIGRATION)
        self.assertIn("to authenticated with check (user_id = (select auth.uid()))", MIGRATION)
        self.assertIn("revoke all on public.passenger_saved_places from anon", MIGRATION)

    def test_saved_places_have_server_enforced_limit(self):
        self.assertIn("pg_advisory_xact_lock", MIGRATION)
        self.assertIn("place_count >= 10", MIGRATION)
        self.assertIn("You can save up to 10 places", MIGRATION)
        self.assertIn("p.role = ", MIGRATION)
        self.assertIn("passenger accounts only", MIGRATION)

if __name__ == "__main__":
    unittest.main()
