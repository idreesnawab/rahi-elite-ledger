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
- Export format: PostgreSQL 17 SQL dumps for roles, application schema, application data, plus `auth.users` and `auth.identities` (including password hashes and provider identity metadata)
- Encryption: GPG symmetric AES-256
- Integrity: SHA-256 manifest; checked before and after encryption/decryption
- Artifact retention: 30 days
- Latest verified run: `52243530447` (successful; [view run](https://github.com/idreesnawab/rahi-elite-ledger/actions/runs/52243530447))
- Latest artifact: `rahi-supabase-encrypted-backup-52243530447`
- Artifact ID: `18028588781`
- Artifact SHA-256 digest: `f645d64536505e29eaa40da4bbbba2091fe0546b70dcfa0f6fd2aa0e7e7baf64`
- Verified result: database export, checksum, AES-256 encryption, decryption, and artifact upload all succeeded.

## Isolated restore test
- Latest verified workflow restored the application SQL schema and data into a disposable PostgreSQL 17 container.
- Result: passed; 40 application tables were restored.
- This test uses minimal local Auth stubs and bypasses FK triggers during data loading because Supabase-managed Auth identities are not included in the application SQL dump.
- This is an application-schema/data restore test, not a full Supabase platform restore or proof that Auth users, sessions, Vault secrets, Storage, Realtime, or project settings can be recreated from this artifact.

## Supabase Auth and Storage
- Live read-only verification query on 2026-12-28: 2 Auth users, 2 Auth identities, and 2 Auth sessions.
- The original encrypted SQL artifact excluded Auth. The workflow was updated on 2026-12-28 to export `auth.users` and `auth.identities` into a separate `auth-data.sql` file inside the same AES-256 encrypted archive, with explicit presence checks after decryption. The first workflow run for this change is required before treating the new Auth export as verified. Active sessions are intentionally not backed up; users must sign in again after recovery.
- Supabase Storage live verification query on 2026-12-28: 0 Storage buckets and 0 Storage objects.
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
- Its deployed source has now been copied into the repository at `supabase/functions/v11-create-team-member/index.ts` (source backup only; no redeployment was performed).
- Supabase migration history is present and was enumerated through the Supabase project tooling during this audit.

## Recovery gaps / items not exported
- Supabase Auth currently has 2 users, 2 identities, and 2 sessions, but these records are not included in the current encrypted SQL artifact. Provider configuration, redirect URLs, SMTP settings, and Auth security settings are also not exported.
- Auth user/identity data export is now implemented in the workflow but awaits a successful post-change run and a full isolated Auth-table restore test. Project-level Auth configuration (providers, redirect URLs, SMTP, leaked-password protection, JWT/signing-key settings) remains outside this workflow and is not exposed by the currently connected Supabase project tools.
- Supabase Vault contents, project secrets, API keys, custom domains, platform-level settings, and Edge Function deployment secrets are not in the encrypted SQL artifact.
- Storage binaries are currently absent (0 buckets / 0 objects), but require separate backup if Storage is used later.
- Latest Supabase security check (2026-12-28): no critical findings; performance and health checks reported no warnings.
- Direct SQL security audit (2026-12-28): 0 public tables without RLS; 0 RLS tables without policies; 0 public tables granting SELECT to `anon`; 0 public SECURITY DEFINER functions executable by `anon`; 0 public SECURITY DEFINER functions without a fixed `search_path`.
- Supabase linter reports 20 SECURITY DEFINER functions executable by `authenticated`. Static source inspection confirms all 20 check `auth.uid()` directly or delegate to permission/manager helpers; the write RPCs also include branch/module permission checks or guarded manager helper calls. This is not a substitute for positive/negative runtime authorization tests with owner, manager, staff, and unauthenticated identities. Do not revoke these grants wholesale: that could disable legitimate ledger functions.
- Supabase Auth leaked-password protection is disabled (confirmed by the security advisor). This is a project-level Auth setting, not a SQL setting; the currently connected project interface does not expose a control to change it. It remains an explicit configuration gap requiring the Auth Dashboard.
- Supabase Free plan has no native point-in-time recovery guarantee equivalent to a paid PITR plan. This workflow is an independent logical backup, not a Supabase-managed full-project snapshot.

## Safe handling
- Never put database passwords, API keys, service-role keys, encryption passphrases, or other secrets in this file or source control.
- Keep the encryption passphrase separately from the artifact. Without it, the encrypted backup cannot be decrypted.
- Download and retain important encrypted artifacts outside GitHub before their 30-day expiry.
