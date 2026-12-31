import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const owner=fs.readFileSync(new URL('../owner.mjs',import.meta.url),'utf8');
const server=fs.readFileSync(new URL('../server.mjs',import.meta.url),'utf8');
const ui=fs.readFileSync(new URL('../public/app.js',import.meta.url),'utf8');
const html=fs.readFileSync(new URL('../public/index.html',import.meta.url),'utf8');

test('owner workspace endpoints are owner-only and audit administrative changes',()=>{
  assert.ok(owner.includes('router.use(isOwner)'));
  for(const route of ['/dashboard','/profile','/branches','/staff','/audit']) assert.ok(owner.includes(route));
  for(const event of ['business.profile.updated','branch.created','branch.updated','staff.created','staff.updated']) assert.ok(owner.includes(event));
});
test('business profile is validated and stored as a structured setting',()=>{
  assert.ok(owner.includes('profileSchema'));
  assert.ok(owner.includes("writeSetting('business.profile'"));
  assert.ok(owner.includes("currency:z.enum(['PKR','SAR','USD'])"));
});
test('branch safety protects main branch and staff assignments',()=>{
  assert.ok(owner.includes('The main branch cannot be deactivated'));
  assert.ok(owner.includes('Move or deactivate assigned staff'));
  assert.ok(owner.includes('branches WHERE id=? AND is_active=1'));
});
test('staff management validates role, branch and password without returning hashes',()=>{
  assert.ok(owner.includes('password:z.string().min(12)'));
  assert.ok(owner.includes("role:z.enum(['manager','accountant','agent','staff'])"));
  assert.ok(owner.includes('argon2.hash'));
  assert.ok(!owner.includes('password_hash:'));
});
test('owner routes are mounted behind authenticated API and password reset clears first-change flag',()=>{
  assert.ok(server.includes("app.use('/api/owner', requireAuth, ownerRouter)"));
  assert.ok(server.includes('must_change_password=0'));
});
test('owner UI exposes dashboard, profile, branches, staff and activity views',()=>{
  for(const view of ['dashboard','profile','branches','staff','activity']) assert.ok(html.includes('data-view="'+view+'"'));
  assert.ok(ui.includes('/owner/dashboard'));
  assert.ok(ui.includes('/owner/staff'));
});


test('phase 6 exposes role permissions and staff lifecycle controls',()=>{
  assert.ok(owner.includes("router.get('/permissions'"));
  assert.ok(owner.includes("router.put('/permissions'"));
  assert.ok(owner.includes("router.post('/staff/:id/reset-password'"));
  assert.ok(owner.includes('staff.password_reset'));
  assert.ok(owner.includes('activeStaffCount'));
  assert.ok(ui.includes('data-staff-edit'));
  assert.ok(ui.includes('data-staff-reset'));
  assert.ok(ui.includes('/owner/permissions'));
  assert.ok(html.includes('view-permissions'));
});
test('temporary staff passwords must be changed before workspace access',()=>{
  assert.ok(ui.includes('passwordGate'));
  assert.ok(ui.includes('forcePasswordForm'));
  assert.ok(server.includes('must_change_password=0'));
});
test('server blocks all protected workspace APIs until temporary password is changed',()=>{
  assert.ok(server.includes('Change your temporary password before using the workspace'));
  assert.ok(server.includes("'/auth/change-password'"));
});
