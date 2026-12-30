# RAHI ELITE Ultimate — Baseline Audit
Date: 2026-12-30
Branch: `ultimate-development-2026-12-30`

## Result
The baseline audit is complete. No production application files, production database rows, or production deployment settings were changed.

## Repository and release isolation
- Repository: `idreesnawab/rahi-elite-ledger`.
- Working branch: `ultimate-development-2026-12-30`, created from `v11-development`.
- Production branch and live site are not the working target.
- The working branch has its own source-control history and does not automatically deploy to production.
- Existing preview workflow is explicitly tied to `v11-development` and deploys an alias against the existing Netlify site ID. It must not be reused for the Ultimate branch without a separately isolated preview site and a verified target.
- The V11 validation workflow previously did not include the Ultimate branch. It has now been extended to run on pushes and pull requests for `ultimate-development-2026-12-30`. This change affects CI trigger configuration only; it does not deploy or change the app.

## Current application structure
- Static single-page HTML application in `index.html` (about 260 KB).
- Existing offline data and sync adapter: `offline-db.js` (about 54 KB).
- App-shell cache: `service-worker.js`.
- Logo assets: `rahi-elite-logo-new.jpg`, `rahi-elite-logo.svg`, `rahi-elite-logo-v2.svg`.
- Supabase browser client uses a publishable key; no service-role key was found in the inspected app bootstrap.
- Current app already has navigation and screens for Dashboard, Customers, Transactions, Vouchers, Bookings, Air Tickets, Visas, Branch Transfers, Umrah Cases, Suppliers, Invoices/Receipts, Cashbook/Ledger, Multi-Currency, Reports, Reconciliation, Backup, and Team Access.
- Current Umrah workflow already includes groups, pilgrims/passport fields, visa tracking, and hotel/transport/flight arrangements. New work should extend/reuse these capabilities rather than duplicate them.
- Existing application is a single HTML/inline-JavaScript codebase rather than a package-managed framework. No root package.json was present in the repository root listing.

## Existing offline and security foundations
- IndexedDB-based local database, encrypted local data unlock, outbox queue, retry handling, and conflict review are present in `offline-db.js` and app bootstrap.
- Existing sync replay uses table allowlists and explicit protection for privileged tables.
- Service worker is registered by the app bootstrap.
- Existing tests include offline database static/runtime and sync runtime coverage.
- Existing branch context, role state, branch membership and granular permissions are already part of V11.
- Existing Supabase migrations include granular permissions, RLS consolidation/enforcement, anon privilege revocation, privileged RPC guards, accounting history protections, Umrah, multi-currency and offline transfer idempotency.

## Supabase production inventory — read-only snapshot
Project ref: `imnzvupmnjgfbqvmihdj`.
A read-only metadata query returned 25 public tables; all 25 reported RLS enabled. The returned row estimates/counts were:
- customers 1; bookings 1; transactions 2; invoices 2; tickets 1; visas 1.
- profiles 1; branches 1; branch_memberships 1; vouchers 1; backup_history 5; currency_exchange_rates 1.
- suppliers, agency_data, customer_payments, supplier_bills, supplier_payments, branch_transfers, umrah_cases, customer_refunds, branch_member_permissions, cashbook_transfers, umrah_groups, umrah_pilgrims and umrah_arrangements: 0 each.
These are live production records and are protected. No row content was read, inserted, updated, or deleted. RLS being enabled is not by itself proof that every policy is correct; policy behavior must be tested in isolated PostgreSQL fixtures.

## Existing automated test coverage
- 30 SQL migration files present.
- 36 entries under `supabase/tests`, including fixtures, SQL checks, static JS checks, offline DB runtime, offline sync runtime, backup/restore runtime, accounting/report, multi-currency and Umrah tests.
- Existing validation workflow creates an isolated PostgreSQL 16 service and runs application syntax, offline tests and migration/security tests against a representative test schema.
- Validation workflow is now configured to include the Ultimate branch. The resulting GitHub Actions run must be checked before claiming the baseline test suite passed.

## Architecture decisions for next milestones
1. Keep V11 financial tables and accounting RPCs authoritative. No parallel ledger or duplicated balances.
2. Extend current customer and booking records with additive CRM/service workflow entities; use stable foreign keys and branch IDs.
3. Reuse ticket, visa, Umrah, supplier and invoice structures wherever appropriate.
4. Add hotel/transport records only after inspecting existing Umrah arrangements and supplier relationships.
5. Implement document metadata and private storage only after reviewing storage policies; never use public passport/document URLs.
6. Quotation-to-booking must not post ledger transactions until the existing invoice/payment workflow is explicitly invoked.
7. Offline writes must be idempotent and conflict-aware. Financial conflicts must require owner review.
8. Customer portal is a later security-gated milestone with strict customer ownership filters.
9. WhatsApp starts with click-to-chat and message templates; no paid/unauthorised automation.
10. Build an isolated preview target before any visual acceptance test. Do not point Ultimate development at the production Netlify site.

## Immediate scope
The safest first feature slice is a CRM/enquiry/follow-up module that reuses the current customer table and existing branch/permission model, introduces only additive tables after schema/permission review, and does not create accounting entries. Subsequent modules should be added one coherent, tested milestone at a time.
