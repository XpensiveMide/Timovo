#!/usr/bin/env python3
"""Offline tests for the TIMOVO Auth trigger attachment restore builder."""
import importlib.util
from pathlib import Path

spec = importlib.util.spec_from_file_location(
    "auth_trigger_baseline", Path(__file__).with_name("prepare_auth_trigger_baseline.py")
)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

def run():
    rows = [
        {"trigger_name": trigger, "function_name": function}
        for trigger, function in module.EXPECTED.items()
    ]
    sql = module.build_trigger_sql(rows)
    assert sql.count("CREATE TRIGGER") == 3
    assert "ON auth.users" in sql
    assert 'EXECUTE FUNCTION public."handle_new_user"();' in sql
    assert sql.endswith("COMMIT;\n")
    for bad in (rows[:-1], rows + [{"trigger_name": "extra", "function_name": "x"}],
                [{"trigger_name": "on_auth_user_created", "function_name": "wrong"}]):
        try:
            module.build_trigger_sql(bad)
        except RuntimeError:
            pass
        else:
            raise AssertionError("Unexpected Auth trigger inventory was accepted")
    print("Auth trigger baseline offline tests passed")

if __name__ == "__main__":
    run()
