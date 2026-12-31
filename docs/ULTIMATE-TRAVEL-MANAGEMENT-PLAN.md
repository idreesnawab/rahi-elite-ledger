# RAHI ELITE Ultimate Travel Management System
## Safe implementation plan — 2026-12-30

### Approved product decisions
- Product: RAHI ELITE Ultimate Travel Management System (complete-plus).
- Preserve the existing RAHI ELITE Ledger V11 and all production records.
- Zero recurring software budget. Prefer free/open-source capabilities and existing free-tier services.
- Mobile + desktop, online + offline where technically possible.
- Build and verify in an isolated development branch. Never deploy this branch to production automatically.
- No production database migrations, deletes, resets, seed data, or financial edits as part of development.

### Verified baseline
- Git repository: `idreesnawab/rahi-elite-ledger`.
- Existing development branch: `v11-development`.
- This work is isolated on `ultimate-development-2026-12-30`, created from `v11-development`.
- The existing app is a static single-page application centred in `index.html`, with offline persistence in `offline-db.js` and app-shell caching in `service-worker.js`.
- The existing app already includes ledger, customers, transactions, bookings, tickets, visas, Umrah, suppliers, invoices/receipts, cashbook, currency, reports, reconciliation, branch transfers, vouchers and backup workflows.
- Existing Supabase schema already contains core V11 tables including customers, bookings, transactions, invoices, tickets, visas, branches, branch memberships, branch permissions, Umrah cases/groups/pilgrims/arrangements, vouchers, cashbook transfers and backup history. Existing rows are present; treat all as protected.
- Existing local IndexedDB registry includes the V11 core tables and outbox/sync metadata. Existing service worker caches the app shell. This is a foundation, not proof that every future module already works offline.
- Netlify production site: `rahieliteledger`; primary URL: `https://rahieliteledger.netlify.app`.
- Supabase project ref: `imnzvupmnjgfbqvmihdj`, currently healthy. No Supabase development branch is configured.

### Architecture
Use a modular monolith: one application, one authenticated user/branch context, one shared relational data model, separate feature modules, and explicit service boundaries. Avoid building unrelated standalone apps.

1. **Core platform**: authentication/session, user profile, branch context, role/permission checks, navigation, settings, activity log, notifications, audit metadata.
2. **Existing Ledger V11**: keep current tables and financial workflows as the authoritative accounting system. New modules link to existing customer, booking, invoice, transaction, supplier and branch IDs. Do not duplicate balances or create parallel ledgers.
3. **CRM**: customer profile, contact history, enquiries/leads, follow-up tasks, service history, notes and consent-aware document references.
4. **Booking operations**: one booking workflow with service-specific detail records for flight, visa, Umrah, hotel and transport. Status history, assigned staff, due dates and customer-facing milestones.
5. **Flight/ticket operations**: passenger details, airline, PNR, ticket number, route, departure/return, supplier cost, selling price, commission, ticket state, cancellation/refund linkage. Internal tracking only unless an authorised airline/GDS API is configured.
6. **Visa operations**: applicant, destination, visa type, application reference, submitted/expiry dates, checklist, internal status and reminders. Government status checks require an authorised external integration.
7. **Umrah operations**: groups, pilgrims, cases, packages, hotel/transport/flight arrangements, rooming lists, group documents and manifests. Reuse existing V11 Umrah tables where they fit.
8. **Hotel and transport**: supplier/provider, location, dates, room/vehicle/service details, cost, selling price, confirmation references and voucher generation.
9. **Document centre**: metadata and secure storage references linked to customer/case/booking. Enforce branch/user access and avoid public buckets for passports/identity documents. Offline availability only for explicitly cached files on trusted devices.
10. **Quotation builder**: reusable service/package line items, validity, currency, cost/price/margin calculations, approval status, PDF output, and convert-to-booking workflow.
11. **Staff/tasks**: assignments, due dates, status, comments, branch scope, activity history and permission-aware dashboards.
12. **Owner dashboard/reports**: bookings pipeline, pending cases, receivables/payables, revenue/expense/profit derived from ledger data, service/branch/staff summaries and export.
13. **Customer portal (later milestone)**: separate customer-safe views with strict ownership checks; never expose staff notes, supplier costs, internal margins, passport files or other customers' data.
14. **WhatsApp helper**: click-to-chat links and editable message templates first. Automated WhatsApp Business Platform messaging is out of scope for zero-cost baseline unless the provider offers a genuinely free approved allowance.

### Data and accounting rules
- Every business record is branch-scoped and carries created/updated timestamps and actor IDs where appropriate.
- Use foreign keys to existing customers, bookings, branches and invoices; use unique idempotency keys for retried writes.
- Financial postings are made only through the existing V11 accounting pathways/RPCs. A booking or quotation must not independently mutate ledger balances.
- Keep supplier cost, customer selling price, paid amount, refund and commission as distinct values.
- Store currency explicitly. Never silently convert currencies or treat exchange rates as current without a dated rate record.
- Use status history/audit records for important workflow transitions.
- Use soft-archive for operational records where history must remain; do not hard-delete accounting history.

### Offline and sync rules
- Offline capability is limited to records and files already cached on that device.
- Local writes are staged in IndexedDB/outbox with stable mutation IDs and visible pending/synced/error states.
- Sync must be idempotent, branch-aware, retry-safe and observable. Never blindly overwrite a newer server record.
- For conflicting edits, preserve both versions or require an authorised resolution; financial conflicts must not auto-merge.
- Online-only capabilities include live airline inventory/fares, government visa verification, WhatsApp delivery, first-time login/device provisioning and uncached documents.
- Do not claim cross-device synchronisation while offline. Cross-device sync occurs after reconnection and server acceptance.

### Security and privacy
- RLS enabled on every exposed table; policies must enforce both authentication and branch/role/record ownership.
- Never use user-editable metadata as an authorization source.
- Never put Supabase service-role credentials or other secrets in browser code.
- Private document storage with narrow policies, short-lived signed access where supported, and audit events for sensitive document access.
- Customer portal queries must be explicitly allowlisted and ownership-scoped.
- Validate all inputs server-side/database-side as well as in the UI.

### Delivery milestones
A. Baseline audit and safety gate: inspect current app, offline layer, RLS, branch permissions, build/deploy configuration and existing tests. Record current schema/table counts and production deploy ID without changing them.
B. Module framework: add modular navigation/route registry and shared UI services on the development branch only.
C. CRM and lead/follow-up module: build against existing customers table and additive tables only where needed.
D. Booking operations and service detail modules: connect existing tickets, visas, Umrah and bookings tables; add hotel/transport records only after schema review.
E. Document centre and quotation builder: private storage design, metadata, PDF and booking conversion.
F. Staff/tasks and owner dashboard: branch-aware task assignment, activity log and reports derived from existing source data.
G. Offline coverage: extend IndexedDB schema, caching and outbox deliberately; add migrations and conflict-resolution tests.
H. Customer portal and WhatsApp helper: implement only after security review; automated external messaging remains optional.
I. QA and release: unit/static tests, database migration tests against an isolated test database, role/branch isolation tests, offline/online tests, PDF tests, restore tests, mobile/desktop checks, and preview deployment review. Production rollout requires a separately verified full backup and explicit release approval.

### Release gates (all must pass)
- No changes to production `main`, current Netlify production deploy, or production Supabase data during development.
- Existing V11 smoke tests continue to pass.
- No duplicate accounting postings under retries or offline sync.
- RLS/branch isolation tests pass for owner, manager and staff.
- Backup and restore are tested against a disposable test database, not production.
- Offline changes survive reload and reconcile without silent data loss.
- PDF/print output and responsive layouts pass on mobile and desktop.
- Free-tier usage limits and storage capacity are documented before launch.

### Cost boundary
The application code and internal workflows can be built using free/open-source tools and existing free-tier services within their published limits. “Zero cost” cannot guarantee unlimited hosting, database/storage, domain, SMS, WhatsApp API, airline/GDS access, government APIs or high-volume traffic. Those external integrations remain disabled unless a genuinely free authorised option is confirmed.

### Immediate next step
Complete a read-only baseline audit of the development branch and tests, then implement the module framework in this isolated branch. Do not merge to `v11-development` or `main` until a preview and all release gates are verified.
