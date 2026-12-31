# RAHI ELITE Ultimate Travel Management System — Phase 1

This is a separate application foundation. It is intentionally isolated from the existing GitHub Pages Ledger and its Supabase project. No production credentials or customer data are used.

## Stack
- Node.js 20+
- Express
- SQLite (local database, foreign keys and WAL)
- Argon2id password hashing
- Server-side SQLite sessions
- Helmet security headers and rate-limited authentication
- Zod input validation

## Run locally
1. Install Node.js 20 or newer.
2. From this directory run `npm install`.
3. Set environment variables (see below).
4. Run `npm start` and open `http://localhost:3000`.

## Environment
- `NODE_ENV`: set to `production` when deployed.
- `PORT`: optional HTTP port (default 3000).
- `DATA_DIR`: optional writable data directory.
- `DATABASE_PATH`: optional SQLite database path.
- `SESSION_SECRET`: required in production; use a long random secret.
- `BOOTSTRAP_TOKEN`: required in production until first Owner setup; use a long one-time secret. Never commit it.

## First Owner
The first Owner is created through `POST /api/auth/bootstrap` with a setup token, name, email and password (minimum 12 characters). The endpoint becomes permanently unavailable after the first Owner exists. Do not expose the bootstrap token in browser code or public logs. The current UI is sign-in only; perform initial bootstrap through a trusted administrative client during private setup.

## Foundation model
- `users`, `branches`, `role_permissions`, `audit_logs`, `app_settings`, `sessions`, `schema_migrations`.
- Roles: Owner, Manager, Accountant, Agent, Staff.
- Owner is always allowed; other roles use least-privilege permission rows.
- Password hashes only; no raw passwords or tokens in audit logs.

## Foundation API\n- `POST /api/auth/bootstrap` — one-time first Owner setup.\n- `POST /api/auth/login`, `POST /api/auth/logout`, `GET /api/auth/me`.\n- `POST /api/auth/change-password` — authenticated current-password check; new password minimum 12 characters.\n- `PUT /api/owner/permissions` — Owner-only updates for Manager, Accountant, Agent and Staff roles.\n- `GET /api/audit` — latest administrative audit records (Owner permission).\n- `GET /api/health` — non-sensitive readiness check.\n\nAll authenticated state-changing API calls require the session CSRF token in `x-csrf-token`.\n\n## Security notes
- Authentication is private; there is no public signup.
- Sessions are server-side, HTTP-only, SameSite Strict, and Secure in production.
- Auth endpoints are rate-limited; request bodies are size-limited.
- Mutating authenticated API requests require a session CSRF token.
- Use HTTPS in production and configure a trusted reverse proxy before deployment.
- This is a Phase 1 development foundation, not a completed production security audit. Review and test deployment settings before real customer or financial data is entered.

## Planned phases
This folder is the separate Ultimate system. The original root app and production deployment must remain unchanged. Later phases will add CRM, travel operations, finance, documents, staff/branches, customer portal, offline sync and recovery in separate reviewed increments.
