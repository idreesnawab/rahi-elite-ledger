# RAHI ELITE Ledger — Disaster Recovery Inventory

Last verified: 2026-12-28 (UTC)

## Project identity and runtime
- Supabase project ref: `imnzvupmnjgfbqvmihdj`
- Supabase region: `ap-northeast-1`
- PostgreSQL engine: `17` (reported server version `17.6.1.166`)
- Supabase project status at verification: `ACTIVE_HEALTHY`
- Application repository: `idreesnawab/rahi-elite-ledger`
- Production branch: `main`
- Development branch: `v11-development`
- Production web app: `https://idreesnawab.github.io/rahi-elite-ledger/`

## Database backup
- Workflow: `.github/workflows/encrypted-supabase-free-backup.yml`
- Trigger: manual, push to `main`, and weekly Monday schedule at 02:23 UTC
- Required GitHub Actions secrets (names only): `SUPABASE_DB_URL`, `BACKUP_ENCRYPTION_PASSPHRASE`
- Export format: PostgreSQL 17 SQL dumps for roles, application schema, and application data
- Encryption: GPG symmetric AES-256
- Integrity: SHA-256 manifest; checked before and after encryption/decryption
- Artifact retention: 30 days
- Latest verified run: `52243263038`
- Latest artifact: `rahi-supabase-encrypted-backup-52243263038`
- Artifact ID: `18029546110`
- Artifact SHA-256 digest: `bc9ad78a56bc51a0533c9c81d6e988158a0f3faa00fa988e708641ac0e31b4a6`
- Verified result: database export, checksum, AES-256 encryption, decryption, and artifact upload all succeeded.

## Isolated restore test
- Latest verified workflow restored the application SQL schema and data into a disposable PostgreSQL 17 container.
- Result: passed; 40 application tables were restored.
- This test uses minimal local Auth stubs and bypasses FK triggers during data loading because Supabase-managed Auth identities are not included in the application SQL dump.
- This is an application-schema/data restore test, not a full Supabase platform restore or proof that Auth users, sessions, Vault secrets, Storage, Realtime, or project settings can be recreated from this artifact.

## Supabase Storage
- Live verification query on 2026-12-28: 0 Storage buckets and 0 Storage objects.
- Therefore no Storage object binaries existed to export at verification time.
- Recheck bucket/object counts before relying on a future recovery. If buckets are added, their binaries need a separate encrypted export; PostgreSQL SQL dumps do not contain those binary files.

## Observed database configuration
- Installed extensions:
  - `pg_stat_statements 1.11` in `extensions`
  - `pgcrypto 1.3` in `extensions`
  - `plpgsql 1.0` in `pg_catalog`
  - `supabase_vault 0.3.1` in `vault`
  - `uuid-ossp 1.1` in `extensions`
- Active Edge Function observed: `v11-create-team-member`, version 2, JWT verification enabled.
- Supabase migration history is present and was enumerated through the Supabase project tooling during this audit.

## Recovery gaps / items not exported
- Supabase Auth users, identities, sessions, provider configuration, redirect URLs, SMTP settings, and auth security settings are managed outside the application dump.
- Supabase Vault contents, project secrets, API keys, custom domains, platform-level settings, and Edge Function deployment secrets are not in the encrypted SQL artifact.
- Storage binaries are currently absent (0 buckets / 0 objects), but require separate backup if Storage is used later.
- Supabase Free plan has no native point-in-time recovery guarantee equivalent to a paid PITR plan. This workflow is an independent logical backup, not a Supabase-managed full-project snapshot.

## Safe handling
- Never put database passwords, API keys, service-role keys, encryption passphrases, or other secrets in this file or source control.
- Keep the encryption passphrase separately from the artifact. Without it, the encrypted backup cannot be decrypted.
- Download and retain important encrypted artifacts outside GitHub before their 30-day expiry.
