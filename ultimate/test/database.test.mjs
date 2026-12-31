import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import Database from 'better-sqlite3';

test('SQLite foundation schema applies and enforces core constraints', () => {
  const db = new Database(':memory:');
  db.pragma('foreign_keys = ON');
  db.exec(fs.readFileSync(new URL('../schema.sql', import.meta.url), 'utf8'));
  const tables = db.prepare("SELECT name FROM sqlite_master WHERE type='table'").all().map(x => x.name);
  for (const name of ['schema_migrations','branches','users','role_permissions','audit_logs','app_settings','sessions']) {
    assert.ok(tables.includes(name), 'missing table: ' + name);
  }
  db.prepare("INSERT INTO branches(id,code,name,is_main) VALUES (?,?,?,1)").run('b1','MAIN-001','Main Branch');
  db.prepare("INSERT INTO users(id,full_name,email,password_hash,role,branch_id) VALUES (?,?,?,?,?,?)").run('u1','Test Owner','owner@example.test','test-hash','owner','b1');
  db.prepare("INSERT INTO role_permissions(role,permission,allowed) VALUES (?,?,?)").run('agent','customers.read',1);
  db.prepare("INSERT INTO audit_logs(id,actor_user_id,event_type,details_json) VALUES (?,?,?,?)").run('a1','u1','test.event','{}');
  assert.equal(db.prepare("SELECT COUNT(*) n FROM users").get().n,1);
  assert.equal(db.prepare("SELECT allowed FROM role_permissions WHERE role='agent' AND permission='customers.read'").get().allowed,1);
  assert.throws(() => db.prepare("INSERT INTO users(id,full_name,email,password_hash,role) VALUES (?,?,?,?,?)").run('u2','Bad Role','bad@example.test','x','unknown'));
  db.close();
});
