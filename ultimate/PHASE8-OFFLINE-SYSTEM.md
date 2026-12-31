# RAHI ELITE Ultimate — Phase 8 Offline System

## Offline-first browser layer
- The app is installable as a Progressive Web App (PWA). The service worker caches the application shell and static assets so the owner workspace and customer portal can reopen without a network connection after the first successful visit.
- API GET responses are cached in the browser's IndexedDB. Previously opened dashboards, registers, branch/staff views, travel operations, Umrah/Hajj, documents and customer portal data can be read offline when a cached response exists.
- Browser data and queued requests are encrypted with AES-GCM. A device-local passphrase (minimum 10 characters) derives the encryption key with PBKDF2. The passphrase is not sent to the server and is not stored. If it is lost, encrypted local data cannot be recovered; server data is unaffected.
- POST, PUT, PATCH and DELETE requests made while offline are stored in an encrypted outbox. They are not represented as completed server operations; the UI displays the pending queue count.
- When connectivity returns, queued changes are replayed after an online authenticated session is available. Each replay carries an idempotency key; the server stores the result so a retry does not create a duplicate.
- A server 409 or authorization rejection is retained as a blocked/conflict item and is not silently overwritten. The user must reconnect and review the underlying record before retrying or recreating the change.
- Print and Save as PDF use the browser's native print dialog and work for documents whose data is already cached on the device.

## Important operating boundaries
- Offline data is local to the current browser/device. It is not automatically shared with another phone or computer. Cross-device synchronization occurs only after queued changes reach the online server.
- A record or page must have been opened successfully online at least once to be available as an offline cached read.
- Offline login is a local encrypted-device unlock for a previously used browser, not a substitute for server authentication. Online login is still required to sync changes.
- Live external actions (airline inventory/ticket issuance, official visa-provider submissions, third-party hotel systems, WhatsApp delivery and similar remote services) cannot execute without connectivity. A locally queued agency record/request can sync later; the remote action itself still requires the relevant online service.
- Do not clear browser site data or uninstall the PWA while there are pending changes. This removes the local outbox. Export/backup and recovery are handled in Phase 9.
- The service worker and browser storage require HTTPS or localhost. Browser storage quotas and device policies can vary.

## Server-side duplicate protection
The `idempotency_records` table records mutation keys and their response per authenticated staff/customer actor. Replaying the same key and payload returns the original response; reusing a key with a different payload is rejected.

## Validation
CI runs JavaScript syntax checks for the server, all feature modules, both browser applications, the offline layer and service worker, followed by the complete Node test suite.

## Deployment boundary
This remains a development branch. The new system has not been deployed or tested in a real browser against a persistent hosted database. Do not use it for live business records until deployment, end-to-end sync, conflict recovery, security and backup tests are completed. Existing Ledger V11 production and its Supabase project remain untouched.
