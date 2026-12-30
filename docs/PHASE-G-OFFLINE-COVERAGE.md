# Phase G — Offline coverage and backup/restore completion

## Scope
This phase closes the operational backup/restore gap for the Phase C–F modules and refreshes the service-worker app-shell cache. Work is isolated to `ultimate-development-2026-12-30`; production `main`, Netlify production, and production Supabase were not changed.

## Implemented
- Branch backups now include CRM leads and follow-ups plus agency-document metadata when the user can view Customers.
- Branch backups now include hotel/transport service operations and quotations when the user can view Bookings.
- Restore accepts these five module tables as optional additions, preserving compatibility with older V11 backup files.
- Restore order places quotation/document/service records after their parent customer/booking tables, and CRM follow-ups after CRM leads.
- Restore permission mapping uses the existing Customers and Bookings permission families; no new accounting pathway is introduced.
- Service-worker cache version advanced to `rahi-elite-v18-shell-v17`; activation removes stale RAHI ELITE app-shell caches from prior versions.

## Offline behavior and limits
- Existing IndexedDB/outbox layer stores the new operational tables and queues supported table mutations.
- Existing sync logic checks server snapshots before replay, preserves conflicts for owner review, retries network failures, and verifies accepted writes. Accounting RPC replay remains limited to explicitly idempotent operations.
- Reports and supplier statements refuse to present incomplete offline cache data. Branch backup similarly refuses to create an incomplete offline file.
- Offline PDF/print workflows use locally cached records and browser print. Private document attachments are not copied into JSON backups or automatically made available offline; metadata and file references are included, while private file upload/open/delete remains internet-dependent.
- First-time authentication/device provisioning and cross-device synchronization require internet. Airline/GDS inventory, government visa checks and external message delivery are not implemented as offline services.

## Verification
- Existing CI gates are retained: JavaScript syntax, offline IndexedDB runtime, offline sync runtime, backup/restore runtime and isolated PostgreSQL migration/security tests.
- Added `supabase/tests/offline_coverage_static.js` to assert Phase C–F offline stores, role-aware backup selection, restore compatibility, service-worker cache version and conflict safeguards.
- CI is the automated verification boundary. No live browser airplane-mode test or production database migration was performed in this phase.

## Release safety
Do not merge or deploy this branch until a preview is reviewed and the owner explicitly approves release. Production schema migrations for CRM, service operations, quotations/documents and staff tasks are still pending deployment.
