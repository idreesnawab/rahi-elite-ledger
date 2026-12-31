# Phase 11 — Worker/D1 migration (isolated staging)

This branch starts a second deployment route without changing Ledger V11 or the existing Express application.

## Why this route
The existing app depends on synchronous `better-sqlite3`, native `argon2`, Express middleware and a filesystem backup flow. Those cannot be deployed unchanged as a Cloudflare Worker. The Worker implementation must use asynchronous D1 statements and Worker-compatible authentication/session primitives.

## Staging resources
- Worker name: `rahi-elite-ultimate-staging`
- D1 binding: `DB`
- D1 database: `rahi-elite-ultimate-staging`
- Database ID: `1a959fe0-aec2-445d-bb8b-2cbfccb81cc3`

## Current implementation boundary
- `src/index.js` exposes only a no-store database health check.
- All business routes remain closed (404) until their full authentication, authorization, validation, audit and branch-isolation behavior is ported.
- No owner account, customer data, credentials or production data are seeded or copied.
- Do not use this scaffold for agency operations.

## Required migration sequence
1. Port auth/bootstrap, secure sessions, CSRF, rate limiting and password hashing to Worker-compatible primitives.
2. Port owner, staff, branches, permissions and audit routes using async D1.
3. Port travel, Umrah/Hajj, documents and customer portal routes.
4. Port idempotent offline sync and conflict handling.
5. Replace filesystem backup/restore with encrypted client-side export plus validated transactional D1 restore.
6. Add browser/device E2E, offline replay, restore-drill and security tests before deployment approval.

## Local validation
Install Wrangler in a disposable development environment, configure the staging account, then run `wrangler dev` and test `GET /api/health`. Do not deploy until all required routes and tests are complete.
