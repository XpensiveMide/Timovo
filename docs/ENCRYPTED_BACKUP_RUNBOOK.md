# TIMOVO encrypted production backups

## Current state: fail-closed, not approved for live export

The backup pipeline uses Supabase's supported CLI logical-backup procedure instead of raw whole-database `pg_dump`. The supported process creates three separate SQL files: `roles.sql`, `schema.sql`, and `data.sql`. The CLI filters Supabase-managed internals and adds compatibility handling; raw whole-database `pg_dump` must not be used as a substitute. The workflow pins Supabase CLI **3.6.0** and explicitly targets the remote database URL with `--remote`, because CLI v3 defaults database commands to the local stack.

Supabase's current backup/restore guide states that the data-only export contains Auth user password hashes, MFA factor secrets, and active refresh-token records. The separate Auth migration guidance says user IDs and password hashes can be migrated, while session continuity depends on signing-key compatibility. This workflow verifies the exported SQL contains data sections for `auth.users` and `auth.identities` without printing any row contents. That is a structural check only; it is not proof that an isolated restore and password sign-in work.

The SQL export also contains application data such as TIMOVO profiles and bookings. Storage object bytes are exported separately. Supabase project settings such as Auth provider configuration/API keys, Edge Functions, Realtime settings, signing keys, and other project-level configuration require separate recovery steps.

## Managed-schema customizations

The normal schema dump does not recreate TIMOVO's custom objects inside Supabase-managed schemas. The read-only production catalog inspection found:
- Three custom triggers on `auth.users`: `on_auth_user_created` → `public.handle_new_user()`, `timovo_create_communication_preferences`, and `timovo_record_signup_consent`.
- Fourteen custom RLS policies on `storage.objects`, covering profile photos, driver/vehicle documents, and trip voice notes.

The pipeline now captures the exact three custom Auth trigger attachments using `scripts/prepare_auth_trigger_baseline.py` and Storage bucket settings/policies using `scripts/prepare_storage_schema_baseline.py`. These are data-free catalog exports: no Auth user rows or Storage object bytes are read by these scripts. The Storage SQL preserves bucket ownership metadata, creation/update timestamps, public/private visibility, AVIF handling, file-size/MIME restrictions, bucket type, versioning status, lifecycle configuration, and all Storage policies. The disposable replay restores the Auth trigger SQL and Storage policy SQL, then checks the exact expected trigger/function mapping and all fourteen policy names. The local Auth integration test exercises all three restored triggers together and supplies the same required age/Terms/Privacy consent metadata used by the real signup flow. Supabase's pg-delta `supabase db diff --remote` workflow remains the documented alternative for future schema-drift reviews; do not copy Supabase's internal managed triggers/functions wholesale.

## Production backup workflow

- Manual-only; no push, pull-request, or scheduled execution.
- Requires a manual confirmation checkbox and repository variable `TIMOVO_BACKUP_PIPELINE_APPROVED=true`. Leave that variable unset until a clean isolated restore is proven.
- Uses a pinned Supabase CLI version and creates roles/schema/data SQL files.
- Uses `--use-copy --data-only` for data and excludes unsupported vector/analytics storage tables as directed by Supabase's guide.
- Checks for required TIMOVO application tables and Auth account data sections without logging SQL contents.
- Exports every Storage bucket's object bytes and a manifest with object paths, byte sizes, and SHA-256 digests.
- Captures three custom Auth trigger attachments and fourteen Storage RLS policies plus full bucket settings as separate SQL recovery artifacts; fails closed if their counts drift.
- Encrypts roles/schema/data SQL, Auth trigger SQL, Storage policy SQL, and the Storage object archive with GnuPG AES-256 before direct Dropbox upload.
- Does not create GitHub artifacts or modify Supabase.
- Uploads larger than 140 MiB fail safely; no unverified chunked-upload implementation is used.

## Required GitHub Actions secrets

Configure these under repository Settings → Secrets and variables → Actions. Never paste values into source code, issues, pull requests, or chat.

| Secret | Purpose |
|---|---|
| `TIMOVO_BACKUP_DB_URL` | Direct PostgreSQL connection URI with SSL required |
| `TIMOVO_SUPABASE_URL` | Supabase project URL |
| `TIMOVO_SUPABASE_SERVICE_ROLE_KEY` | Service-role credential for Storage export; treat as root credential |
| `TIMOVO_BACKUP_PASSPHRASE` | Unique random passphrase of at least 32 characters |
| `TIMOVO_DROPBOX_ACCESS_TOKEN` | Dropbox token with minimum required `files.content.write` access |

Keep the encryption passphrase separately from Dropbox and GitHub. Losing it makes archives unrecoverable.

## Required validation before approval

1. Run the SQL export only after the pipeline is reviewed and credentials are configured securely.
2. Restore roles/schema/data into a genuinely isolated Supabase project using Supabase's documented order and transaction/trigger guidance.
3. Compare Auth user and identity counts; verify existing password sign-in and representative OAuth identities if configured. Check MFA behavior and signing-key/session continuity; plan for reauthentication if keys differ.
4. Initialize the target's managed Auth/Storage schemas, restore application schema/functions, then apply the separately captured Storage bucket/policy SQL and Auth trigger SQL. Verify all bucket settings, the exact three trigger/function mappings, and fourteen Storage policy names.
5. Restore Storage object bytes and compare every object count and SHA-256 hash; recreate bucket settings and verify access policies.
6. Recreate Auth providers, redirect URLs, secrets, Edge Functions, Realtime publications, and other project configuration.
7. Test passenger/driver sign-in, profile persistence, booking history, driver workflow, and private file access against the isolated restore.

No production export or restore is approved by this runbook. Keep `TIMOVO_BACKUP_PIPELINE_APPROVED` unset until all restore tests pass. Never restore over the live TIMOVO project.

## Archive layout

- `01-DATABASE`: encrypted `roles.sql`, `schema.sql`, and `data.sql` archives.
- `03-STORAGE-FILES`: encrypted Storage object archive and manifest, plus bucket settings and Storage RLS policy SQL.
- `02-AUTHENTICATION`: encrypted Auth account rows are in `data.sql`, with custom Auth trigger attachments in a separate encrypted SQL file. Auth provider configuration and signing keys still need separate recovery.

A green CI run validates code and test fixtures only. A successful live workflow would confirm encrypted upload and integrity checks, not a complete project restore. Disaster recovery remains incomplete until a clean isolated restore succeeds.
