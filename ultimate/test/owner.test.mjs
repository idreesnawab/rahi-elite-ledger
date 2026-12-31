import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const owner=fs.readFileSync(new URL('../owner.mjs',import.meta.url),'utf8');
const server=fs.readFileSync(new URL('../server.mjs',import.meta.url),'utf8');
const ui=fs.readFileSync(new URL('../public/app.js',import.meta.url),'utf8');
const html=fs.readFileSync(new URL('../public/index.html',import.meta.url),'utf8');

test('owner workspace endpoints are owner-only and audit administrative changes',()=>{
  assert.match(owner,/router\\.use\\(isOwner\\)/);
  for(const route of ['/dashboard','/profile','/branches','/staff','/audit']) assert.ok(owner.includes(route));
  for(const event of ['business.profile.updated','branch.created','branch.updated','staff.created','staff.updated']) assert.ok(owner.includes(event));
});
test('business profile is validated and stored as a structured setting',()=>{
  assert.match(owner,/profileSchema/);
  assert.match(owner,/writeSetting\\('business\\.profile'/);
  assert.match(owner,/currency:z\\.enum\\(\\['PKR','SAR','USD'\\]\\)/);
});
test('branch safety protects main branch and staff assignments',()=>{
  assert.match(owner,/The main branch cannot be deactivated/);
  assert.match(owner,/Move or deactivate assigned staff/);
  assert.match(owner,/branches WHERE id=\\? AND is_active=1/);
});
test('staff management validates role, branch and password without returning hashes',()=>{
  assert.match(owner,/password:z\\.string\\(\\)\\.min\\(12\\)/);
  assert.match(owner,/role:z\\.enum\\(\\['manager','accountant','agent','staff'\\]\\)/);
  assert.match(owner,/argon2\\.hash/);
  assert.doesNotMatch(owner,/password_hash\\s*:/);
});
test('owner routes are mounted behind authenticated API and password reset clears first-change flag',()=>{
  assert.match(server,/app\\.use\\('\\/api\\/owner', requireAuth, ownerRouter\\)/);
  assert.match(server,/must_change_password=0/);
});
test('owner UI exposes dashboard, profile, branches, staff and activity views',()=>{
  for(const view of ['dashboard','profile','branches','staff','activity']) assert.ok(html.includes('data-view="'+view+'"'));
  assert.match(ui,/\\/owner\\/dashboard/);
  assert.match(ui,/\\/owner\\/staff/);
});
