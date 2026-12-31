# RAHI ELITE Ultimate — Phase 10 Final Verification & Launch Gate

## Scope
This phase is the final integration and release-readiness gate for Phases 1–9. It does not merge or deploy the Ultimate system into the existing Ledger V11 production site.

## Automated verification
The Phase 10 GitHub Actions workflow:
- Installs the Ultimate application's Node 20 dependencies.
- Syntax-checks the server, all API modules, browser scripts and service worker.
- Runs the complete Node test suite, including authentication, permissions, branch scope, travel operations, Umrah/Hajj, documents, customer portal, offline queue and encrypted backup/recovery tests.
- Produces a machine-readable npm dependency audit report and uploads it as a short-lived CI artifact.
- Writes severity counts into the Actions run summary.

A successful test job proves only that the automated checks passed in GitHub's runner. It is not a penetration test, real-device test, database restore drill or hosting verification.

## Release acceptance checklist

| Gate | Required evidence | Current status |
|---|---|---|
| Automated integration suite | Phase 10 CI green; all tests pass | Pending CI result |
| Dependency security | No unresolved critical/high npm advisories; review moderate/low findings | Pending audit report and remediation |
| Authentication and permissions | Automated auth, role, CSRF, session and branch-isolation tests pass | Automated tests only |
| Offline behavior | Encrypted cache/outbox, replay idempotency and conflict tests pass | Automated tests only; physical-device network-cut test pending |
| Backup integrity | Encrypted export/inspect/restore tests pass | Automated tests only; independent real restore drill pending |
| Mobile and desktop | Real browser/device checks at narrow and wide viewports | Not performed in this CI |
| Hosted persistence | Separate non-production host with durable storage, HTTPS, session persistence and restart test | Not configured/verified |
| Production separation | No change to Ledger V11 main, live Pages site or existing Supabase project | Preserved; verify before any future release |
| External integrations | Official airline/visa/WhatsApp credentials and provider approval where required | Not configured; remote actions require internet |
| Business launch | All above gates evidenced and owner-approved | BLOCKED until outstanding gates pass |

## Phase 10 security remediation
- Removed the vulnerable third-party `connect-sqlite3` / `sqlite3` session adapter and replaced it with a first-party SQLite-backed Express session store using the existing database.
- Added focused session-store tests for persistence, lookup, expiry, touch, destroy and clear.
- Upgraded Zod to the patched v4 release and committed a reproducible npm lockfile.
- The first post-remediation audit reported zero vulnerabilities across 119 installed packages. The current CI uses `npm ci` and blocks critical/high advisories; the final clean run remains the acceptance evidence.

## Security and operational boundaries
- Do not use the existing production Supabase project `imnzvupmnjgfbqvmihdj` for this application.
- Do not merge this branch or any Ultimate PR into `main`; do not change the production GitHub Pages workflow.
- Do not point the application at production Ledger V11 data.
- The app currently uses Express and SQLite. A static GitHub Pages site cannot run this server or provide durable SQLite storage. A hosting target must prove persistent disk/database behavior before any customer data is entered.
- Keep `SESSION_SECRET` and `BOOTSTRAP_TOKEN` in the host's secret manager, never in source control. Use a unique long random value for each.
- Keep `DATA_DIR` on durable storage with restricted filesystem permissions. Test restart and backup/restore before launch.
- Do not place real passport numbers, scans, credentials or payment-card data in notes or unapproved fields.
- Airline inventory, ticket issuance, official visa submissions, WhatsApp delivery and similar third-party actions require connectivity and authorized provider services.

## Required manual staging drill before launch
1. Deploy only to an isolated staging environment with a dedicated empty database and durable storage.
2. Confirm HTTPS, secure cookies, owner bootstrap, staff role restrictions, CSRF, rate limiting and branch isolation.
3. Create synthetic customer, travel, Umrah/Hajj, quotation, invoice and receipt records. Never use live customer data for this drill.
4. Disconnect the test device from the network; confirm cached views, encrypted local unlock, queued mutations and pending indicators.
5. Reconnect; confirm authenticated replay, no duplicate records, and visible handling of conflicts/authorization failures.
6. Export an encrypted backup, verify its fingerprint, restore into a disposable database, and compare record counts and key relationships.
7. Restart the staging host and confirm data and sessions behave as documented.
8. Test print/Save PDF, portal privacy, mobile and desktop layouts in real browsers.
9. Review the dependency audit and resolve all critical/high advisories; record the exact accepted residual risk for lower-severity findings.
10. Only after evidence is recorded, request a separate explicit production deployment decision.

## Current launch decision
**Not approved for live business use.** Automated tests and code checks can be completed in this branch, but there is no verified persistent hosted environment, no real-browser/device end-to-end test, and no independent restore drill. This is an intentional safety gate, not a claim that the application is deployed or ready for live records.
