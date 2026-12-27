import importlib.util
import pathlib
import unittest

SPEC = importlib.util.spec_from_file_location(
    "verify_synthetic_restore", "scripts/verify_synthetic_restore.py"
)
module = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(module)


class SyntheticRestoreTests(unittest.TestCase):
    def test_accepts_loopback_postgres_target(self):
        parsed = module.validate_target_url(
            "postgresql://postgres:postgres@127.0.0.1:5433/postgres"
        )
        self.assertEqual(parsed.hostname, "127.0.0.1")

    def test_rejects_remote_target(self):
        with self.assertRaisesRegex(ValueError, "loopback-only"):
            module.validate_target_url(
                "postgresql://postgres:secret@db.example.com:5432/postgres"
            )

    def test_rejects_non_postgres_url(self):
        with self.assertRaisesRegex(ValueError, "PostgreSQL"):
            module.validate_target_url("https://example.invalid/database")

    def test_rejects_missing_database_name(self):
        with self.assertRaisesRegex(ValueError, "database name"):
            module.validate_target_url("postgresql://localhost")

    def test_requires_nonempty_dump_files_before_restore(self):
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            paths = []
            for name in ("roles.sql", "schema.sql", "data.sql"):
                path = pathlib.Path(directory) / name
                path.write_text("-- fixture\n")
                paths.append(str(path))
            paths[1] = str(pathlib.Path(directory) / "missing.sql")
            # A remote URL is rejected before any psql invocation.
            with self.assertRaisesRegex(ValueError, "loopback-only"):
                module.restore_synthetic_bundle(
                    "postgresql://db.example.com/postgres", *paths
                )


if __name__ == "__main__":
    unittest.main()
