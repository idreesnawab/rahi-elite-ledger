# RAHI ELITE Ultimate — Phase 9 Backup & Recovery

## Coverage
The owner-only backup includes every branch and the complete application business dataset: branches, staff users and password hashes, role permissions, agency settings, travel records, Umrah/Hajj cases, travelers and pilgrimage invoices/receipts, quotations/invoices/receipts, customer portal accounts and requests, and audit history. Ephemeral web sessions and the idempotency replay cache are deliberately excluded; sessions are not portable and replay keys are cleared during restore.

## Encrypted JSON backup
1. Sign in as Owner and open Backup & Recovery while online.
2. Select Create encrypted backup.
3. Set and confirm a passphrase of at least 12 characters.
4. Save the generated JSON file and keep the passphrase separately and securely.
5. The file is encrypted in the browser using AES-256-GCM; PBKDF2-SHA-256 with 250,000 iterations derives the encryption key. Password hashes are included inside the encrypted payload so staff/customer accounts can be recovered.

The passphrase is never sent to the server or stored. If it is lost, the encrypted backup cannot be decrypted.

## Restore protections
- The browser decrypts the file locally and calculates a SHA-256 fingerprint.
- The server validates format, schema version, exact table/column sets, branch ownership references, and existence of at least one active Owner.
- The Owner must type `RESTORE RAHI ELITE DATA` and confirm a second warning.
- Before any change, the server writes a pre-restore JSON safety snapshot under the application data directory with directory mode 0700 and file mode 0600.
- Restore runs in one SQLite transaction, deletes children before parents, inserts parents before children, checks foreign keys, and verifies an active Owner remains.
- Any failure rolls back all database changes. Idempotency replay records are cleared to prevent old requests replaying against restored state.
- Pre-restore snapshots can be downloaded only by Owner; the UI encrypts them before saving them to the device.

## Operational boundaries
- Backup and restore are online-only and require Owner authentication. Restore is destructive by design and must be used only after checking the preview.
- Keep at least two encrypted backup copies in separate safe locations. Do not store the passphrase in the same place as the backup file.
- This backup covers the application SQLite database tables, not host-level files, uploaded passport scans, or third-party provider systems. No passport scans are currently part of this application's data model.
- The backup JSON contains password hashes before encryption. Never share an unencrypted export or a backup passphrase.
- Production Ledger V11 and its Supabase project are separate and untouched.

## Validation and release boundary
CI validates migration SQL, backup coverage, encryption, owner-only authorization, pre-restore snapshot creation, fingerprint confirmation, foreign-key checks and transaction rollback guards. A live restore drill on a disposable hosted test database and browser E2E verification remain required before business use. Do not use this development branch as the production service.
