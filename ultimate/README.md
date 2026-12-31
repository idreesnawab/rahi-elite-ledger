# RAHI ELITE Ultimate Travel Management System — Phase 3

## Travel Operations
Phase 3 adds one operational register for the agency's seven service lines:
- Umrah
- Hajj
- Visa processing
- Air tickets
- Hotels
- Transport
- Tours

Each record supports customer name and contact, internal reference/PNR/file number, supplier/provider, origin and destination, start and end dates, passenger/guest count, workflow status, service details and private internal notes.

## Workflow and access
- Statuses: Pending, Processing, Confirmed, Completed, Cancelled and On hold.
- Create, list, search/filter, update status and archive records.
- Branch isolation: non-owner users can access only records for their assigned branch; owner can work across active branches.
- API read/write authorization uses existing `bookings.read` and `bookings.write` role permissions.
- Administrative actions are recorded in the audit log.
- Archive is a soft-delete; records are not physically removed.
- Inputs are validated server-side, including date ordering and passenger-count bounds.
- No passport scans or full passport numbers are stored in this phase. Do not enter sensitive identity-document data in free-text notes.

## API
- `GET /api/travel/meta`
- `GET /api/travel?type=&status=&q=&limit=`
- `POST /api/travel`
- `PATCH /api/travel/:id`
- `DELETE /api/travel/:id` (soft archive)

All endpoints require a valid session. Mutations require the session CSRF token.

## Validation
From this directory: `npm install`, `npm run check`, `node --check travel.mjs`, `node --check public/app.js`, and `npm test`. GitHub Actions runs the Phase 3 checks.

## Deployment and operational boundary
This is still a development branch. It has not been deployed or browser-tested against a persistent hosted production database. Do not enter live customer records or use it for live travel operations until the hosting, persistence, backup, access-control and end-to-end checks are completed. The existing production Ledger V11 and its Supabase project remain untouched.
\n\n## Phase 6 — Staff and Branch Administration\n- Owner-only staff creation, editing, activation/deactivation and password reset. Staff roles cannot be promoted to owner through these tools.\n- Staff assignment to active branches; branch deactivation is blocked while active staff remain assigned; main branch cannot be deactivated.\n- Role permission matrix for manager, accountant, agent and staff; owner permissions remain protected.\n- Temporary passwords are Argon2id hashed and require a password change before workspace access.\n- Branch directory reports assigned and active staff counts; staff directory reports last sign-in.\n- Staff, branch, password-reset and permission changes are audit logged. Active-user checks are performed on every API request.\n\nValidation: `npm run check`, `node --check owner.mjs`, `node --check public/app.js`, and `npm test`. This remains a development branch and is not a live deployment.\n