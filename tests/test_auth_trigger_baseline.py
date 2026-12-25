import unittest

from scripts.prepare_auth_trigger_baseline import EXPECTED, build_trigger_sql


class AuthTriggerBaselineTests(unittest.TestCase):
    def test_builds_only_the_expected_custom_auth_triggers(self):
        rows = [
            {"trigger_name": name, "function_name": function}
            for name, function in EXPECTED.items()
        ]
        sql = build_trigger_sql(rows)
        self.assertIn('CREATE TRIGGER "on_auth_user_created"', sql)
        self.assertIn('EXECUTE FUNCTION public."handle_new_user"()', sql)
        self.assertEqual(sql.count("CREATE TRIGGER"), len(EXPECTED))
        self.assertTrue(sql.startswith("-- TIMOVO custom auth.users trigger attachments only."))
        self.assertTrue(sql.endswith("COMMIT;\n"))

    def test_rejects_missing_trigger(self):
        rows = [
            {"trigger_name": name, "function_name": function}
            for name, function in EXPECTED.items()
            if name != "on_auth_user_created"
        ]
        with self.assertRaisesRegex(RuntimeError, "Unexpected TIMOVO Auth trigger inventory"):
            build_trigger_sql(rows)

    def test_rejects_unexpected_trigger(self):
        rows = [
            {"trigger_name": name, "function_name": function}
            for name, function in EXPECTED.items()
        ]
        rows.append({"trigger_name": "unexpected_trigger", "function_name": "unexpected_function"})
        with self.assertRaisesRegex(RuntimeError, "Unexpected TIMOVO Auth trigger inventory"):
            build_trigger_sql(rows)

    def test_rejects_function_mismatch(self):
        rows = [
            {"trigger_name": name, "function_name": function}
            for name, function in EXPECTED.items()
        ]
        rows[0]["function_name"] = "wrong_function"
        with self.assertRaisesRegex(RuntimeError, "mismatched"):
            build_trigger_sql(rows)


if __name__ == "__main__":
    unittest.main()
