# RAHI ELITE Ultimate — Phase 4: Umrah & Hajj Management

This phase adds a dedicated pilgrimage operations module alongside the general travel register.

## Included
- Separate Umrah and Hajj booking types, individual and group bookings.
- Package name, lead customer, group, dates, traveler count and reference.
- Visa application lifecycle and booking lifecycle statuses.
- Makkah and Madinah hotel / room fields, airline and flight schedule, transport and ziyarat plans.
- Sale price, estimated cost, calculated gross package margin, and currency.
- Traveler register with names, phone and optional last four passport digits only. Full passport numbers and scans are not stored here.
- Persisted invoice and receipt records with unique document numbers and browser print / Save as PDF action.
- Group/package summary report.
- Authenticated API, permission checks, branch scoping, validation, soft archive and audit events.

## API
- GET /api/umrah-hajj/meta
- GET /api/umrah-hajj
- POST /api/umrah-hajj
- PATCH /api/umrah-hajj/:id
- DELETE /api/umrah-hajj/:id (soft archive)
- GET and POST /api/umrah-hajj/:id/travelers
- GET and POST /api/umrah-hajj/:id/documents
- GET /api/umrah-hajj/reports/groups

## Boundaries
Package price and estimated cost are operational figures; they are not posted into the Ledger V11 financial core or represented as reconciled accounting entries. Visa status is tracked internally and does not submit applications to government or airline systems. This remains a development build until free persistent hosting/database architecture and real browser acceptance tests are verified.
