# RAHI ELITE Ultimate — Phase 5: Document Center

## Scope
A shared document center for customer-facing quotations, invoices and receipts.

## Features
- Create quotation, invoice and receipt records with unique document numbers.
- Customer name, phone and email, issue date and due date, currency and service subject.
- Multiple line items with quantity, unit price and calculated totals.
- Discount, amount received, outstanding balance and document status.
- Convert an existing quotation into a separately numbered invoice without deleting the original quotation.
- Search and filter by document type and status.
- Print-ready customer document layout and browser Print / Save as PDF.
- Branch isolation for non-owner staff; owner can assign a document to an active branch.
- Permission checks, server-side validation, audit events and soft archive.

## API
- GET /api/documents/meta
- GET /api/documents?type=&status=&q=
- GET /api/documents/:id
- POST /api/documents
- PATCH /api/documents/:id
- POST /api/documents/:id/convert
- DELETE /api/documents/:id (soft archive)

## Financial boundary
Document totals and payment tracking are operational document records only. They are not posted to Ledger V11 or represented as reconciled accounting transactions. The user must separately record and reconcile actual money movements in the approved financial ledger workflow. The browser's PDF function uses the device print dialog; it does not require a paid PDF service.

## Security and release boundary
All endpoints require an authenticated session and CSRF token for mutations. Access uses existing booking read/write permissions and branch scoping. This is a development phase; do not use it for live business until the complete system is deployed to verified persistent hosting and has passed end-to-end acceptance tests.
