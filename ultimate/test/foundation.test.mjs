import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const schema=fs.readFileSync(new URL('../schema.sql',import.meta.url),'utf8');
const server=fs.readFileSync(new URL('../server.mjs',import.meta.url),'utf8');
const db=fs.readFileSync(new URL('../db.mjs',import.meta.url),'utf8');

test('foundation schema contains isolated core entities and constraints',()=>{
  for(const table of ['branches','users','role_permissions','audit_logs','app_settings','sessions','schema_migrations']) assert.match(schema,new RegExp('CREATE TABLE IF NOT EXISTS '+table));
  assert.match(schema,/CHECK \(role IN \('owner','manager','accountant','agent','staff'\)\)/);
  assert.match(schema,/FOREIGN KEY|REFERENCES branches/);
});

test('public signup is absent and first owner bootstrap is one-time guarded',()=>{
  assert.match(server,/\/api\/auth\/bootstrap/);
  assert.match(server,/ownerCount\(\) > 0/);
  assert.doesNotMatch(server,/\/api\/auth\/signup/);
});

test('passwords use Argon2id and sessions are protected',()=>{
  assert.match(server,/argon2\.hash/);
  assert.match(server,/argon2\.verify/);
  assert.match(server,/httpOnly: true/);
  assert.match(server,/sameSite: 'strict'/);
  assert.match(server,/secure: production/);
});

test('mutating API calls require CSRF token and auth is rate limited',()=>{
  assert.match(server,/x-csrf-token/);
  assert.match(server,/safeEqual/);
  assert.match(server,/loginLimiter/);
});

test('role permission enforcement and audit records exist',()=>{
  assert.match(server,/requirePermission/);
  assert.match(db,/role_permissions/);
  assert.match(db,/audit_logs/);
  assert.match(server,/auth\.login/);
});
