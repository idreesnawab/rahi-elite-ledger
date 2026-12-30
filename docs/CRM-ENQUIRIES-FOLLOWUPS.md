# CRM enquiries and follow-ups — Phase C

## Delivered on isolated development branch
- Branch-scoped enquiry records with customer name, optional existing-customer link, phone, email, source, service interest, estimated value/currency, notes and pipeline status.
- Status pipeline: new, contacted, qualified, converted and lost.
- Follow-up schedule linked to each enquiry, with due date/time, notes, open/done/cancelled status and mark-done action.
- Search and status filtering, KPI cards for total/new/qualified/due enquiries.
- Reuses the existing V11 customer permission family; no new role or permission bypass.
- Adds two IndexedDB stores to the encrypted offline database. Pending offline edits use the existing outbox and conflict-aware sync pipeline.
- CRM records do not create invoices, payments, transactions or ledger postings.
- Additive SQL migration adds branch checks, indexes, authenticated-only grants and RLS policies.
- Migration and static/runtime source checks are included in isolated CI.

## Safety boundary
This phase adds only new CRM tables and new application UI in the isolated branch. It does not alter existing customer rows, V11 accounting tables, production Supabase, production Netlify, or the production main branch. The migration is tested only in the disposable PostgreSQL CI service; it has not been applied to production.

## Online/offline notes
Previously cached CRM records and locally staged edits are available offline after the user has logged in and unlocked the device's encrypted local database. First-time login/device setup still requires internet. Offline changes sync when online; cross-device availability begins only after server sync.
