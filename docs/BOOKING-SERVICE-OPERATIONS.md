# Phase D — Booking service operations

Added branch-scoped hotel and transport operational records linked to existing V11 bookings, customers and suppliers. Records include provider, confirmation reference, service dates, location, details, status, currency and reference-only cost/customer amounts.

The module does not create accounting postings. Invoices, receipts, customer payments and supplier bills remain in the existing V11 finance workflows. The table is protected by branch permission checks and row-level security. Local records use the existing encrypted IndexedDB/outbox pipeline. First login/device provisioning and cross-device synchronization require connectivity.

The migration is exercised in disposable CI only; it is not applied to production Supabase.
