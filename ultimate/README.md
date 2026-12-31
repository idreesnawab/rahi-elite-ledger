# RAHI ELITE Ultimate Travel Management System — Phase 2

Phase 2 adds the Owner Control Center and agency administration to the separate Ultimate application. It remains isolated from the existing GitHub Pages Ledger and its Supabase production database.

## Owner workspace
- Dashboard with branch/team counts and recent administrative activity.
- Agency profile settings: official name, registered name, contact details, office address, country, default currency and timezone.
- Branch directory: create, activate and deactivate branches. Main branch cannot be deactivated; a branch with active assigned staff cannot be deactivated.
- Staff directory: create accounts for Manager, Accountant, Agent and Staff; assign a branch; activate/deactivate accounts.
- Activity log for business profile, branch and staff administration.
- Owner-only authorization on all Phase 2 management endpoints.
- New staff passwords are Argon2id-hashed and must be changed after first sign-in.

## API
- `GET /api/owner/dashboard`
- `GET/PUT /api/owner/profile`
- `GET/POST /api/owner/branches`, `PATCH /api/owner/branches/:id`
- `GET/POST /api/owner/staff`, `PATCH /api/owner/staff/:id`
- `GET /api/owner/audit`

All writes require authentication and the session CSRF token. Owner routes reject non-owner roles. User passwords are never returned by the API.

## Validation
Run `npm install`, `npm run check`, `node --check public/app.js`, `node --check owner.mjs`, and `npm test` from this folder. GitHub Actions runs these checks on the Phase 2 branch.

## Deployment status
This is a development branch, not a live hosted production system. Do not enter real customer, passport, booking or financial data until a persistent secure hosting and database target is provisioned and a full browser/security test is completed. The existing production system is unchanged.
