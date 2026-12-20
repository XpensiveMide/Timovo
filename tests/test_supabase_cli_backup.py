# Regression coverage for fail-closed managed-schema backup validation.
import importlib.util
import pathlib
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location(
    "verify_supabase_cli_backup", "scripts/verify_supabase_cli_backup.py"
)
module = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(module)


class SupabaseCliBackupTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = pathlib.Path(self.temp.name)
        self.roles = self.root / "roles.sql"
        self.schema = self.root / "schema.sql"
        self.data = self.root / "data.sql"
        self.roles.write_text("-- roles fixture\n")
        self.schema.write_text(
            "CREATE TABLE public.profiles (id uuid);\n"
            "CREATE TABLE public.bookings (id uuid);\n"
        )
        self.data.write_text(
            "COPY public.profiles (id) FROM stdin;\n"
            "COPY public.bookings (id) FROM stdin;\n"
        )

    def tearDown(self):
        self.temp.cleanup()

    def test_accepts_application_only_cli_export_bundle(self):
        sizes = module.verify_cli_backup(self.roles, self.schema, self.data)
        self.assertEqual(len(sizes), 3)
        self.assertTrue(all(size > 0 for size in sizes))

    def test_rejects_missing_application_data(self):
        self.data.write_text("COPY public.profiles (id) FROM stdin;\n")
        with self.assertRaisesRegex(RuntimeError, "missing required TIMOVO application"):
            module.verify_cli_backup(self.roles, self.schema, self.data)

    def test_rejects_managed_auth_or_storage_schema_ddl(self):
        for ddl in ("CREATE TABLE auth.users (id uuid);\n",
                    "CREATE TABLE storage.buckets (id text);\n"):
            with self.subTest(ddl=ddl):
                self.schema.write_text(
                    "CREATE TABLE public.profiles (id uuid);\n"
                    "CREATE TABLE public.bookings (id uuid);\n" + ddl
                )
                with self.assertRaisesRegex(RuntimeError, "Managed Auth/Storage schema DDL"):
                    module.verify_cli_backup(self.roles, self.schema, self.data)

    def test_rejects_unverified_managed_auth_or_storage_data(self):
        for copy in ("COPY auth.users (id) FROM stdin;\n",
                     "COPY storage.buckets (id) FROM stdin;\n"):
            with self.subTest(copy=copy):
                self.data.write_text(
                    "COPY public.profiles (id) FROM stdin;\n"
                    "COPY public.bookings (id) FROM stdin;\n" + copy
                )
                with self.assertRaisesRegex(RuntimeError, "Managed Auth/Storage data export is unverified"):
                    module.verify_cli_backup(self.roles, self.schema, self.data)

    def test_rejects_missing_application_schema_table(self):
        self.schema.write_text("CREATE TABLE public.profiles (id uuid);\n")
        with self.assertRaisesRegex(RuntimeError, "missing required TIMOVO tables"):
            module.verify_cli_backup(self.roles, self.schema, self.data)


if __name__ == "__main__":
    unittest.main()
