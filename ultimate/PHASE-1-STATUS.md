# Phase 1 status — Foundation and Security

Implemented in this branch:
- Separate `ultimate/` application folder, independent from the root production app.
- Express server and local SQLite foundation with schema migration marker.
- User, branch, role-permission, session, settings and audit-log tables.
- Owner, Manager, Accountant, Agent and Staff roles with least-privilege permission defaults.
- First-owner bootstrap endpoint protected by a private environment token and one-time owner-exists guard.
- Argon2id password hashing, server-side SQLite sessions, HTTP-only/SameSite cookies, production Secure cookies.
- Rate-limited authentication endpoints, input validation, request body limits, Helmet headers, CSRF checks for authenticated state-changing API requests.
- Login/logout, current-session and health endpoints.\n- Owner-only role-permission update API with audit records.\n- Authenticated password change with current-password verification.\n- Bootstrap session regeneration to reduce session-fixation risk.
- Responsive navy/gold sign-in and owner shell.
- README and environment template.
- Static foundation tests and GitHub Actions CI workflow.

Not yet verified:
- A successful CI run on this branch.
- Runtime installation and live login/bootstrap test.
- Production deployment, HTTPS proxy configuration and security audit.
- A separate hosted database/auth provider. No existing production Supabase connection is configured or used.

This phase must not be treated as production-ready until those checks pass. The existing GitHub Pages system and its production data are not changed by this branch.
