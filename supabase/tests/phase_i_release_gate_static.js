'use strict';
const fs=require('node:fs');
const assert=require('node:assert/strict');
const report=fs.readFileSync('docs/PHASE-I-FINAL-QA-RELEASE.md','utf8');
const workflow=fs.readFileSync('.github/workflows/validate-v11.yml','utf8');
const worker=fs.readFileSync('service-worker.js','utf8');
const app=fs.readFileSync('index.html','utf8');
const portal=fs.readFileSync('customer-portal.html','utf8');
const deploy=fs.readFileSync('.github/workflows/deploy-v11-preview.yml','utf8');
for(const phrase of [
 'Automated CI: PASS. Production release: NOT APPROVED / NOT READY.',
 'latest release-candidate validation run `52819800226` completed successfully',
 'Pull request #12 is open and mergeable',
 'No production Supabase migration or data mutation',
 'Real Android/desktop airplane-mode test',
 'dedicated test Auth user',
 'balance `-$0.16`',
 'Latest deployment `6b3555ee4c0ecaea5eb1d32d` belongs to branch'
]) assert.ok(report.includes(phrase),'Release report missing safety statement: '+phrase);
assert.match(workflow,/ultimate-release-candidate-2026-12-30/,'Validation workflow must cover the release candidate');
assert.match(worker,/url\.pathname\.endsWith\('\/customer-portal\.html'\)/,'Customer portal must remain network-only');
assert.doesNotMatch(portal,/signUp\s*\(/i,'Customer portal must not expose public self-registration');
assert.match(app,/IS_NONPRODUCTION_PREVIEW/,'Ledger must identify non-production Netlify previews');
assert.match(app,/if\(IS_NONPRODUCTION_PREVIEW\)\{showLoginMessage/,'Ledger login must be blocked on preview hosts');
assert.match(portal,/IS_NONPRODUCTION_PREVIEW/,'Customer portal must identify non-production Netlify previews');
assert.match(portal,/if\(IS_NONPRODUCTION_PREVIEW\)\{return showMessage/,'Customer portal sign-in must be blocked on preview hosts');
assert.match(deploy,/--alias="\$\{GITHUB_REF_NAME\}"/,'Preview deployment must use a branch-scoped alias');
assert.match(deploy,/cp -R modules dist\/modules/,'Preview must include feature modules');
assert.match(deploy,/customer-portal\.html/,'Preview must include customer portal page');
assert.doesNotMatch(deploy,/--prod(?:\s|$)|--prod-if-unlocked/,'Preview workflow must never publish production');
assert.match(deploy,/ultimate-release-candidate-2026-12-30/,'Preview workflow must include the release candidate branch');
console.log('Phase I release-gate checks passed: CI, production isolation, portal network-only boundary, no public signup and branch-only preview safety.');
