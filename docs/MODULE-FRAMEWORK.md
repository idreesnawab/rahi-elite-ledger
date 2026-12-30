# RAHI ELITE module framework — Phase B

## Scope
This phase introduces a small, dependency-free module lifecycle layer around the existing V11 single-page application. It does not replace V11 screens or accounting logic.

## Components
- `modules/module-registry.js`: stable module IDs, metadata, registration, lookup, activation and lifecycle subscriptions.
- `modules/shared-services.js`: shared browser-safe helpers for UUIDs, HTML escaping and date formatting.
- `index.html`: existing `showTab` navigation now activates the matching registered module before rendering its legacy V11 tab.
- `service-worker.js`: precaches both module scripts so the new shell layer remains available offline.
- `supabase/tests/module_framework_runtime.js`: isolated runtime contract checks, included in the source validation workflow.

## Existing modules registered
Dashboard, Customers, Transactions, Vouchers, Bookings, Air Tickets, Visas, Branch Transfers, Umrah, Suppliers, Invoices/Receipts, Cashbook, Multi-Currency, Reports, Reconciliation, Backup and Team Access.

## Security boundary
The registry is a presentation/lifecycle facility only. It is not an authorization system. Existing V11 permission checks, Supabase RLS, branch scoping and accounting RPC guards remain authoritative. A module being registered does not grant a user access to it.

## Data and release safety
- No database schema or production data was changed.
- No production branch or production Netlify deployment was changed.
- CRM and other new business features are intentionally not represented as completed in this phase.
- The isolated development branch is `ultimate-development-2026-12-30`.
