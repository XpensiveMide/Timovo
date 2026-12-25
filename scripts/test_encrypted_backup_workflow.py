#!/usr/bin/env python3
"""Static safety contract for TIMOVO's manual encrypted-backup workflow."""
from pathlib import Path
import re

WORKFLOW = Path(__file__).resolve().parents[1] / ".github/workflows/encrypted-production-backup.yml"


def main() -> int:
    source = WORKFLOW.read_text(encoding="utf-8")
    checks = {
        "manual dispatch remains the only trigger": bool(re.search(r"(?m)^  workflow_dispatch:", source)) and not re.search(r"(?m)^  (push|pull_request|schedule):", source),
        "two-key fail-closed approval gate remains": "inputs.confirm_live_backup == true && vars.TIMOVO_BACKUP_PIPELINE_APPROVED == 'true'" in source,
        "UTC date and run attempt are validated": 'date -u +%F' in source and '"$GITHUB_RUN_ID" =~ ^[0-9]+$' in source and '"$GITHUB_RUN_ATTEMPT" =~ ^[0-9]+$' in source,
        "destination is isolated per date, run and attempt": 'prefix="/TIMOVO-BACKUP-${date_utc}/run-${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"' in source,
        "legacy fixed destination is absent": "TIMOVO-BACKUP-2026-12-08" not in source,
        "all six encrypted archives upload via database loop and three explicit uploads": source.count("upload_encrypted_backup_to_dropbox.py") == 4 and "for name in roles schema data; do" in source,
        "temporary archive listing is cleaned unconditionally": "if: always()" in source and "/tmp/storage-archive-list.txt" in source,
        "no live backup approval is silently enabled": "TIMOVO_BACKUP_PIPELINE_APPROVED == 'true'" in source,
    }
    required_helpers = [
        "verify_supabase_cli_backup.py",
        "backup_supabase_storage.py",
        "verify_storage_backup.py",
        "upload_encrypted_backup_to_dropbox.py",
    ]
    for helper in required_helpers:
        checks[f"required backup helper exists: {helper}"] = (
            Path(__file__).resolve().parent / helper
        ).is_file()

    runbook = Path(__file__).resolve().parents[1] / "docs/ENCRYPTED_BACKUP_RUNBOOK.md"
    runbook_text = runbook.read_text(encoding="utf-8").lower()
    checks["runbook explicitly blocks production backup until Auth recovery is proven"] = (
        "not operational" in runbook_text and "do not dispatch" in runbook_text
        and "does not produce an auth account-data archive" in runbook_text
        and "no production backup has been executed" in runbook_text
    )
    checks["Auth export prototype has offline tests but remains unintegrated"] = (
        (Path(__file__).resolve().parent / "backup_supabase_auth_data.py").is_file()
        and (Path(__file__).resolve().parent / "test_backup_supabase_auth_data.py").is_file()
        and "backup_supabase_auth_data.py" not in source
    )

    checks["runbook identifies Auth export as an unintegrated prototype"] = (
        "the prototype" in runbook_text
        and "remains unintegrated" in runbook_text
        and "not called by the production workflow" in runbook_text
        and "does not produce an auth account-data archive" in runbook_text
    )

    # Fail closed: Auth export is not integrated. The contract must not pretend
    # that the prototype is called or that the workflow contains Auth data.
    checks["workflow does not claim Auth account-data recovery coverage"] = (
        "backup_supabase_auth_data.py" not in source
        and "auth-data" not in source.lower()
        and "timovo-auth-data" not in source.lower()
    )

    for label, passed in checks.items():
        print(f'{"PASS" if passed else "FAIL"}: {label}')
    return 0 if all(checks.values()) else 1


if __name__ == "__main__":
    raise SystemExit(main())
