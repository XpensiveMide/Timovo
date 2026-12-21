import pathlib
import re
import unittest

MIGRATION = pathlib.Path("supabase/migrations/20261221000100_passenger_rewards_referrals.sql").read_text()

class PassengerRewardsMigrationTests(unittest.TestCase):
    def test_rewards_tables_are_owner_scoped(self):
        for table in ("passenger_reward_accounts", "passenger_reward_ledger", "passenger_referrals"):
            self.assertRegex(MIGRATION, rf"create table if not exists public\.{table}")
            self.assertRegex(MIGRATION, rf"alter table public\.{table} enable row level security")

    def test_client_cannot_write_reward_ledger_or_balances(self):
        self.assertIn("revoke all on public.passenger_reward_accounts from anon, authenticated", MIGRATION)
        self.assertIn("revoke all on public.passenger_reward_ledger from anon, authenticated", MIGRATION)
        self.assertIn("grant select on public.passenger_reward_ledger to authenticated", MIGRATION)

    def test_points_are_awarded_only_when_trip_transitions_to_completed(self):
        self.assertIn("new.status = 'completed' and old.status is distinct from 'completed'", MIGRATION)
        self.assertIn("'ride:' || new.id::text", MIGRATION)
        self.assertIn("least(floor(fare / 100)::bigint, 5000)", MIGRATION)

    def test_referral_bonus_is_idempotent_and_authenticated(self):
        self.assertIn("'referral:' || new.customer_id::text", MIGRATION)
        self.assertIn("grant execute on function public.timovo_set_passenger_referral(text) to authenticated", MIGRATION)
        self.assertIn("grant execute on function public.timovo_get_my_rewards() to authenticated", MIGRATION)
        self.assertIn("referrer = caller_id", MIGRATION)

    def test_reward_activity_rpc_is_private_to_authenticated_owner(self):
        self.assertIn("where l.user_id = auth.uid()", MIGRATION)
        self.assertIn("limit 20", MIGRATION)
        self.assertIn("grant execute on function public.timovo_get_my_reward_activity() to authenticated", MIGRATION)
        self.assertIn("revoke all on function public.timovo_get_my_reward_activity() from public, anon", MIGRATION)

    def test_rewards_and_referrals_reject_non_customer_accounts(self):
        self.assertEqual(MIGRATION.count("if caller_role is distinct from 'customer' then raise exception 'Passenger account required'; end if;"), 2)
        self.assertEqual(MIGRATION.count("select p.role into caller_role from public.profiles p where p.id = caller_id;"), 2)

    def test_referral_bonus_requires_pending_referral_record(self):
        self.assertIn("and status = 'pending';", MIGRATION)
        self.assertIn("where referred_user_id = new.customer_id", MIGRATION)
        self.assertIn("""if found then
        insert into public.passenger_reward_ledger""", MIGRATION)

    def test_trigger_function_cannot_be_called_by_clients(self):
        self.assertIn("revoke all on function public.timovo_award_completed_ride_points() from public, anon, authenticated", MIGRATION)
        self.assertIn("create trigger timovo_award_completed_ride_points", MIGRATION)
        self.assertIn("least(floor(fare / 100)::bigint, 5000)", MIGRATION)

    def test_points_are_limited_to_ngn_fares_and_referral_requires_points(self):
        self.assertIn("upper(coalesce(new.currency, '')) = 'NGN'", MIGRATION)
        self.assertIn("if referrer is not null and awarded_points > 0 then", MIGRATION)

    def test_no_client_supplied_points_or_fare_award_rpc(self):
        self.assertNotRegex(MIGRATION, r"create or replace function public\.(?:award_points|redeem_points)")

    def test_referral_record_failure_rolls_back_account_link(self):
        self.assertIn("""if not found then
    raise exception 'Referral could not be recorded; transaction rolled back';
  end if;""", MIGRATION)

if __name__ == "__main__":
    unittest.main()
