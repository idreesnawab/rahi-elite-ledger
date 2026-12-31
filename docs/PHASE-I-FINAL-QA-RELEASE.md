# Phase I — Final QA and Release Preparation

Date: 2026-12-30

## Release candidate and production safety

- Release candidate branch: `ultimate-release-candidate-2026-12-30`.
- Release candidate is based directly on production `main`, whose inspected SHA was `fe075ef5e4ac57d1fa9c6adebdfbf0b7d693f316`.
- Pull request #12 is open and mergeable: https://github.com/idreesnawab/rahi-elite-ledger/pull/12
- The pull request is not merged. Production `main` remains unchanged.
- No production Supabase migration or data mutation, Netlify production deployment, customer account provisioning, or customer portal activation has been performed.
- The earlier development branch had a divergent history; this release candidate avoids that by porting the application and feature migrations onto a fresh branch based on current `main`. Do not merge the old development branch wholesale.

## Automated validation

The latest release-candidate validation run `52819800226` completed successfully on revision `4f2c20ea8c44b5694e919b8d0ff0685e16a05b93`:
- `syntax`: PASS
- `backup-restore`: PASS
- `migration`: PASS

The migration job ran against an isolated PostgreSQL fixture, not the production Supabase database. It exercised the new CRM, hotel/transport, quotations/private documents, staff tasks and customer portal migrations with their SQL checks. The backup/restore job restored typed JSON backup data into an isolated test database and verified the records.

The successful run also includes the final release-gate assertions for the branch-scoped Netlify preview, portal network-only boundary, no public self-registration and production deployment safety. The three jobs (`syntax`, `backup-restore`, `migration`) and all listed steps completed successfully.

## Production Supabase read-only audit

The connected production Supabase project was inspected without changing it:
- Project status: active/healthy.
- All 25 listed public tables have Row Level Security enabled.
- Existing V11 migrations are present through offline-transfer idempotency.
- The five new feature migrations are not applied in production; the corresponding CRM, service operations, quotations/documents, staff tasks and customer portal tables are therefore not yet live.
- Read-only function privilege audit found no anonymous execution on the inspected SECURITY DEFINER functions; each has a pinned search_path. Authenticated execution remains for intended V11 RPCs and is guarded by user/branch checks in the existing security tests.
- Supabase Advisor still reports a warning that leaked-password protection is disabled. This is an Auth hardening setting, not an application test failure, and has not been changed.

## Feature acceptance matrix

| Area | Automated evidence | Live acceptance still required |
|---|---|---|
| V11 ledger/accounting | Existing V11 checks and isolated migration tests pass | Owner login and accounting smoke test on the release preview |
| CRM/follow-ups | Static/runtime and SQL migration tests pass | Create, edit, follow-up and permission checks with test accounts |
| Hotel/transport | Static/runtime and SQL migration tests pass | Create/edit/print voucher using a disposable booking |
| Quotes/private documents | Static/runtime and SQL migration tests pass | Private storage upload/download and cross-branch denial with a test account |
| Staff tasks/dashboard | Static/runtime and SQL migration tests pass | Owner/manager/staff role matrix using separate test accounts |
| Offline/online | IndexedDB, sync and backup runtime checks pass | Real Android/desktop airplane-mode test, reload, reconnect and conflict review |
| Backup/restore | Automated full JSON-to-Postgres restore test passes | Device export/restore and PDF/print check on the release preview |
| Customer portal | SQL/static allowlist and no-public-signup checks pass | Sign in with a dedicated test Auth user; verify own-customer-only data and disabled access |
| WhatsApp helper | Static checks pass; no automatic sending | Verify editable click-to-chat draft with a test phone number |

## Preview and browser-test boundary

- The existing Netlify production site remains `https://rahieliteledger.netlify.app`.
- Existing Netlify branch deployments inspected belong to `v11-development`, not this release-candidate branch.
- A branch-scoped Netlify preview is deployed and ready: https://ultimate-release-candidate-2026-12-30--rahieliteledger.netlify.app/ . Latest deployment `6b3555ee4c0ecaea5eb1d32d` belongs to branch `ultimate-release-candidate-2026-12-30`; it uses a branch alias and is not the production site. Netlify metadata shows that deployment was built from commit `c13259ebdb1dd852eca4966e091d3e31802d13f4`, not the latest tested candidate SHA, so it must not be treated as a current-code preview.
- All non-production Netlify preview hosts now disable staff and customer sign-in. The preview is visual-only and cannot access production data through the app login flows.
- Live browser QA was not started: TinyFish browser automation returned insufficient funds (balance `-$0.16`), and Netlify Agent Runner is unavailable because the team has no remaining AI credits. No browser session or live user journey was executed. The available GitHub/Netlify connectors do not provide an alternate interactive browser session.
- Because the preview and live browser checks are outstanding, the whole release is **not yet fully passed** even though automated CI passed.

## Release decision

**Automated CI: PASS. Production release: NOT APPROVED / NOT READY.**

Do not deploy the five feature migrations to production or publish the release candidate until a real preview has been built and the remaining browser, role-isolation, storage, portal, offline/online and print/backup checks pass. Do not use production records for test writes.

## Remaining acceptance gates

1. Regenerate and verify the Netlify branch preview from the exact latest candidate commit; the currently inspected preview is stale.
2. Run rendered browser QA on desktop and a supported mobile viewport; exercise the safe signed-out journey and then authenticated workflows with dedicated test accounts.
3. Run airplane-mode/reconnect tests, PDF/print and export/restore on actual devices.
4. Test private document storage, role/branch isolation and customer portal access against a disposable Supabase test database and dedicated test Auth users.
5. Review/resolve the leaked-password protection warning where the available Supabase plan permits.
6. Take and verify a fresh production backup immediately before any separately approved release.
7. Obtain explicit release approval before production migration or deployment.
